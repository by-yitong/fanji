import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import '../core/version.dart';
import 'models/release_models.dart';

/// GitHub 更新服务：查询 Release、下载安装包
class UpdateService {
  UpdateService({Dio? dio}) : _dio = dio ?? _createDio();

  final Dio _dio;

  static Dio _createDio() {
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'User-Agent': kUserAgent,
          'Accept': 'application/vnd.github+json',
        },
      ),
    );
  }

  /// 查询最新正式版 Release
  ///
  /// [owner] / [repo] 为 GitHub 仓库坐标；[currentVersion] 为当前安装的版本。
  /// [includePrerelease] 为 true 时也会考虑预发布版本。
  Future<UpdateCheckResult> checkLatest({
    required String owner,
    required String repo,
    required AppVersion currentVersion,
    bool includePrerelease = false,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        'https://api.github.com/repos/$owner/$repo/releases',
        queryParameters: {'per_page': 20},
      );
      final list = response.data ?? const [];
      ReleaseInfo? best;
      for (final item in list) {
        if (item is! Map) continue;
        final release = ReleaseInfo.fromJson(Map<String, dynamic>.from(item));
        if (release == null) continue;
        if (release.draft) continue;
        if (release.prerelease && !includePrerelease) continue;
        final version = release.version;
        if (version == null) continue;
        if (best == null || version > (best.version ?? AppVersion.zero)) {
          best = release;
        }
      }
      if (best == null) {
        return UpdateCheckResult(currentVersion: currentVersion);
      }
      final latest = best.version ?? AppVersion.zero;
      return UpdateCheckResult(
        currentVersion: currentVersion,
        release: best,
        hasUpdate: latest > currentVersion,
      );
    } on DioException catch (e) {
      throw UpdateException(_describe(e));
    }
  }

  /// 下载 APK 到应用外部缓存目录，返回本地文件路径。
  ///
  /// [onProgress] 回调参数为（已下载字节数, 总字节数）；总字节数未知时为 -1。
  /// [cancelToken] 可用于取消下载。
  Future<String> downloadApk(
    ReleaseAsset asset, {
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    final dir = await getExternalStorageDirectory() ??
        await getTemporaryDirectory();
    final target = File('${dir.path}/${_safeName(asset.name)}');
    // 已存在的同名文件先删掉，避免写入到旧文件残留内容
    if (await target.exists()) {
      await target.delete();
    }
    try {
      await _dio.download(
        asset.downloadUrl,
        target.path,
        onReceiveProgress: onProgress,
        cancelToken: cancelToken,
        options: Options(
          followRedirects: true,
          // GitHub 附件会 302 到 objects.githubusercontent.com
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      return target.path;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw UpdateException('下载已取消');
      }
      throw UpdateException(_describe(e));
    }
  }

  /// 清理旧的安装包
  Future<void> cleanDownloads() async {
    try {
      final dir = await getExternalStorageDirectory();
      if (dir == null) return;
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // 清理失败不影响使用
    }
  }

  /// 去掉文件名里可能造成路径问题的字符
  static String _safeName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return cleaned.isEmpty ? 'update.apk' : cleaned;
  }

  static String _describe(DioException e) {
    final status = e.response?.statusCode;
    if (status == 403) {
      return 'GitHub 接口访问受限（可能触发频率限制），请稍后再试';
    }
    if (status == 404) {
      return '没有找到发布版本，请确认仓库已发布 Release';
    }
    if (status != null && status >= 400) {
      return 'GitHub 接口返回异常（HTTP $status）';
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return '网络超时，请检查网络后重试';
      case DioExceptionType.connectionError:
        return '无法连接到 GitHub，请检查网络';
      default:
        return '更新失败：${e.message ?? e.type.name}';
    }
  }
}
