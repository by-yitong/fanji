import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/constants.dart';
import '../core/version.dart';
import '../data/models/release_models.dart';
import '../data/update_service.dart';
import 'providers.dart' show sharedPrefsProvider;

/// 更新状态机
enum UpdatePhase {
  /// 尚未检查
  idle,

  /// 正在检查
  checking,

  /// 已是最新
  upToDate,

  /// 发现新版本，等待用户决定
  available,

  /// 正在下载
  downloading,

  /// 下载完成，等待安装
  ready,

  /// 出错
  error,
}

/// 更新状态
class UpdateState {
  const UpdateState({
    this.phase = UpdatePhase.idle,
    this.currentVersion,
    this.release,
    this.asset,
    this.downloaded = 0,
    this.total = -1,
    this.speed = 0,
    this.filePath,
    this.error,
    this.ignoredTag,
  });

  final UpdatePhase phase;
  final AppVersion? currentVersion;
  final ReleaseInfo? release;
  final ReleaseAsset? asset;

  /// 已下载字节数
  final int downloaded;

  /// 总字节数，未知时为 -1
  final int total;

  /// 下载速度（字节/秒）
  final double speed;

  /// 下载完成后的本地文件路径
  final String? filePath;

  final String? error;

  /// 用户选择忽略的版本 tag
  final String? ignoredTag;

  /// 下载进度 0..1，总大小未知时为 null
  double? get progress {
    if (total <= 0) return null;
    return (downloaded / total).clamp(0.0, 1.0);
  }

  /// 进度百分比文本
  String get progressText {
    final value = progress;
    if (value == null) return _formatBytes(downloaded);
    return '${(value * 100).toStringAsFixed(0)}%';
  }

  /// 速度文本
  String get speedText {
    if (speed <= 0) return '';
    return '${_formatBytes(speed.round())}/s';
  }

  /// 剩余字节文本
  String get sizeText {
    if (total <= 0) return _formatBytes(downloaded);
    return '${_formatBytes(downloaded)} / ${_formatBytes(total)}';
  }

  /// 当前 release 是否被用户忽略
  bool get isIgnored =>
      ignoredTag != null && release?.tagName == ignoredTag;

  /// 是否有可下载的新版本（未被忽略）
  bool get hasUpdate =>
      phase == UpdatePhase.available && release != null && !isIgnored;

  UpdateState copyWith({
    UpdatePhase? phase,
    AppVersion? currentVersion,
    ReleaseInfo? release,
    bool clearRelease = false,
    ReleaseAsset? asset,
    int? downloaded,
    int? total,
    double? speed,
    String? filePath,
    bool clearFilePath = false,
    String? error,
    bool clearError = false,
    String? ignoredTag,
  }) {
    return UpdateState(
      phase: phase ?? this.phase,
      currentVersion: currentVersion ?? this.currentVersion,
      release: clearRelease ? null : (release ?? this.release),
      asset: asset ?? this.asset,
      downloaded: downloaded ?? this.downloaded,
      total: total ?? this.total,
      speed: speed ?? this.speed,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      error: clearError ? null : (error ?? this.error),
      ignoredTag: ignoredTag ?? this.ignoredTag,
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final text = value >= 100
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    return '$text ${units[unit]}';
  }
}

/// 更新控制器
class UpdateController extends Notifier<UpdateState> {
  CancelToken? _cancelToken;
  int _lastBytes = 0;
  DateTime? _lastTick;

  @override
  UpdateState build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final ignored = prefs.getString(_kIgnoredTag);
    // 启动时读取当前版本号（非阻塞）
    Future.microtask(_loadCurrentVersion);
    return UpdateState(ignoredTag: ignored);
  }

  static const _kIgnoredTag = 'update_ignored_tag';

  UpdateService get _service => ref.read(updateServiceProvider);

  Future<void> _loadCurrentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final version = AppVersion.tryParse(info.version);
      if (version != null) {
        state = state.copyWith(currentVersion: version);
      }
    } catch (_) {
      // 读取失败不影响使用
    }
  }

  /// 检查是否有新版本
  Future<void> check({bool silent = false}) async {
    if (state.phase == UpdatePhase.checking ||
        state.phase == UpdatePhase.downloading) {
      return;
    }
    state = state.copyWith(phase: UpdatePhase.checking, clearError: true);
    try {
      var current = state.currentVersion;
      if (current == null) {
        final info = await PackageInfo.fromPlatform();
        current = AppVersion.tryParse(info.version) ?? AppVersion.zero;
      }
      final result = await _service.checkLatest(
        owner: kUpdateRepoOwner,
        repo: kUpdateRepoName,
        currentVersion: current,
      );
      final release = result.release;
      if (release == null) {
        state = state.copyWith(
          phase: UpdatePhase.upToDate,
          currentVersion: current,
          clearRelease: true,
        );
        return;
      }
      final asset = release.pickApk(_deviceAbis());
      state = state.copyWith(
        phase: result.hasUpdate ? UpdatePhase.available : UpdatePhase.upToDate,
        currentVersion: current,
        release: release,
        asset: asset,
      );
    } on UpdateException catch (e) {
      state = state.copyWith(phase: UpdatePhase.error, error: e.message);
    } catch (e) {
      state = state.copyWith(
        phase: UpdatePhase.error,
        error: silent ? null : '检查更新失败：$e',
      );
    }
  }

  /// 开始下载当前 release 的安装包
  Future<void> download() async {
    final asset = state.asset ?? state.release?.pickApk(_deviceAbis());
    if (asset == null) {
      state = state.copyWith(
        phase: UpdatePhase.error,
        error: '这个版本没有提供安装包，请到 GitHub 手动下载',
      );
      return;
    }
    _cancelToken = CancelToken();
    _lastBytes = 0;
    _lastTick = DateTime.now();
    state = state.copyWith(
      phase: UpdatePhase.downloading,
      asset: asset,
      downloaded: 0,
      total: asset.size > 0 ? asset.size : -1,
      speed: 0,
      clearError: true,
      clearFilePath: true,
    );
    try {
      final path = await _service.downloadApk(
        asset,
        cancelToken: _cancelToken,
        onProgress: (received, total) {
          final now = DateTime.now();
          final last = _lastTick;
          var speed = state.speed;
          if (last != null) {
            final elapsed = now.difference(last).inMilliseconds;
            if (elapsed >= 400) {
              speed = (received - _lastBytes) * 1000 / elapsed;
              _lastBytes = received;
              _lastTick = now;
            }
          }
          state = state.copyWith(
            downloaded: received,
            total: total > 0 ? total : state.total,
            speed: speed,
          );
        },
      );
      state = state.copyWith(
        phase: UpdatePhase.ready,
        filePath: path,
        speed: 0,
      );
    } on UpdateException catch (e) {
      state = state.copyWith(phase: UpdatePhase.error, error: e.message);
    } catch (e) {
      state = state.copyWith(phase: UpdatePhase.error, error: '下载失败：$e');
    } finally {
      _cancelToken = null;
    }
  }

  /// 取消下载
  void cancelDownload() {
    _cancelToken?.cancel('用户取消');
    _cancelToken = null;
    state = state.copyWith(
      phase: UpdatePhase.available,
      downloaded: 0,
      speed: 0,
      clearFilePath: true,
    );
  }

  /// 安装已下载的 APK
  Future<void> install() async {
    final path = state.filePath;
    if (path == null) return;
    final result = await OpenFilex.open(
      path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      state = state.copyWith(
        error: '无法启动安装程序：${result.message}。请到系统设置里允许「安装未知应用」',
      );
    }
  }

  /// 忽略当前版本（之后不再提示）
  Future<void> ignoreCurrent() async {
    final tag = state.release?.tagName;
    if (tag == null) return;
    await ref.read(sharedPrefsProvider).setString(_kIgnoredTag, tag);
    state = state.copyWith(ignoredTag: tag, phase: UpdatePhase.idle);
  }

  /// 清除忽略记录
  Future<void> clearIgnored() async {
    await ref.read(sharedPrefsProvider).remove(_kIgnoredTag);
    state = state.copyWith(ignoredTag: null);
  }

  /// 回到空闲状态
  void reset() {
    state = state.copyWith(
      phase: UpdatePhase.idle,
      downloaded: 0,
      speed: 0,
      clearError: true,
    );
  }

  /// 设备支持的 ABI（按优先级）
  static List<String> _deviceAbis() {
    if (!Platform.isAndroid) return const ['arm64-v8a'];
    try {
      // 通过 ABI 环境信息判断；取不到时默认 arm64-v8a（覆盖绝大多数现代机型）
      final abi = Platform.environment['TARGET_CPU_ABI'];
      if (abi != null && abi.isNotEmpty) {
        return [abi, 'arm64-v8a', 'armeabi-v7a'];
      }
    } catch (_) {
      // 忽略
    }
    return const ['arm64-v8a', 'armeabi-v7a', 'x86_64'];
  }
}

final updateServiceProvider = Provider<UpdateService>(
  (ref) => UpdateService(),
);

final updateProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);
