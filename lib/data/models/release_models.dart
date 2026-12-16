import '../../core/version.dart';

/// GitHub Release 中的一个附件
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
    this.contentType,
  });

  final String name;
  final String downloadUrl;
  final int size;
  final String? contentType;

  /// 是否为 APK 安装包
  bool get isApk => name.toLowerCase().endsWith('.apk');

  /// 附件大小（可读文本）
  String get sizeText {
    if (size <= 0) return '';
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = size.toDouble();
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

  static ReleaseAsset? fromJson(Map<String, dynamic> json) {
    final url = json['browser_download_url']?.toString();
    final name = json['name']?.toString();
    if (url == null || url.isEmpty || name == null || name.isEmpty) {
      return null;
    }
    return ReleaseAsset(
      name: name,
      downloadUrl: url,
      size: (json['size'] as num?)?.toInt() ?? 0,
      contentType: json['content_type']?.toString(),
    );
  }
}

/// GitHub Release 信息
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.assets,
    this.publishedAt,
    this.prerelease = false,
    this.draft = false,
  });

  final String tagName;
  final String name;

  /// 发布说明（Markdown）
  final String body;
  final String htmlUrl;
  final List<ReleaseAsset> assets;
  final DateTime? publishedAt;
  final bool prerelease;
  final bool draft;

  /// tag 解析出的版本号
  AppVersion? get version => AppVersion.tryParse(tagName);

  /// 展示标题：优先用 release 名称，其次用 tag
  String get displayTitle => name.trim().isNotEmpty ? name.trim() : tagName;

  /// 所有 APK 附件
  List<ReleaseAsset> get apkAssets =>
      assets.where((asset) => asset.isApk).toList();

  /// 发布日期文本
  String get dateText {
    final time = publishedAt;
    if (time == null) return '';
    final local = time.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  static ReleaseInfo? fromJson(Map<String, dynamic> json) {
    final tag = json['tag_name']?.toString();
    if (tag == null || tag.isEmpty) return null;
    final rawAssets = json['assets'];
    final assets = <ReleaseAsset>[];
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is Map) {
          final asset = ReleaseAsset.fromJson(Map<String, dynamic>.from(item));
          if (asset != null) assets.add(asset);
        }
      }
    }
    final published = json['published_at']?.toString();
    return ReleaseInfo(
      tagName: tag,
      name: json['name']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      htmlUrl: json['html_url']?.toString() ?? '',
      assets: assets,
      publishedAt: published == null ? null : DateTime.tryParse(published),
      prerelease: json['prerelease'] == true,
      draft: json['draft'] == true,
    );
  }

  /// 按设备 ABI 挑选最合适的 APK。
  ///
  /// [abi] 为设备支持的 ABI 列表，按优先级排列（如 `['arm64-v8a', 'armeabi-v7a']`）。
  /// 找不到对应架构时退回到通用包（名称含 `universal` / `fat`），再退回第一个 APK。
  ReleaseAsset? pickApk(List<String> abi) {
    final apks = apkAssets;
    if (apks.isEmpty) return null;

    for (final target in abi) {
      final lower = target.toLowerCase();
      for (final asset in apks) {
        if (asset.name.toLowerCase().contains(lower)) return asset;
      }
    }
    for (final asset in apks) {
      final lower = asset.name.toLowerCase();
      if (lower.contains('universal') || lower.contains('fat')) return asset;
    }
    return apks.first;
  }
}

/// 检查更新的结果
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    this.release,
    this.hasUpdate = false,
  });

  final AppVersion currentVersion;
  final ReleaseInfo? release;
  final bool hasUpdate;

  /// 已是最新（或没有可用的正式发布）
  bool get isUpToDate => !hasUpdate;
}

/// 更新异常
class UpdateException implements Exception {
  UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}
