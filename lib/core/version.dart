/// 语义化版本号，用于比较「当前版本」与 GitHub Release 的 tag
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, {this.build = 0});

  final int major;
  final int minor;
  final int patch;

  /// 构建号（pubspec 里 `+` 后面的数字）
  final int build;

  static final AppVersion zero = const AppVersion(0, 0, 0);

  /// 解析版本字符串，兼容 `v1.2.3`、`1.2.3`、`1.2.3+4`、`1.2`、`1` 等写法。
  /// 无法解析时返回 null。
  static AppVersion? tryParse(String? raw) {
    if (raw == null) return null;
    var text = raw.trim();
    if (text.isEmpty) return null;
    // 去掉前缀 v / V
    if (text.startsWith('v') || text.startsWith('V')) {
      text = text.substring(1);
    }
    // 去掉 +build
    var build = 0;
    final plus = text.indexOf('+');
    if (plus >= 0) {
      build = int.tryParse(text.substring(plus + 1).trim()) ?? 0;
      text = text.substring(0, plus);
    }
    // 忽略预发布后缀（-beta.1 等），按正式版比较
    final dash = text.indexOf('-');
    if (dash >= 0) {
      text = text.substring(0, dash);
    }
    text = text.trim();
    if (text.isEmpty) return null;

    final parts = text.split('.');
    final numbers = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part.trim());
      if (value == null) return null;
      numbers.add(value);
    }
    if (numbers.isEmpty) return null;
    return AppVersion(
      numbers[0],
      numbers.length > 1 ? numbers[1] : 0,
      numbers.length > 2 ? numbers[2] : 0,
      build: build,
    );
  }

  /// 是否为预发布版本（tag 中带 `-beta` 等后缀）
  static bool isPrerelease(String? raw) {
    if (raw == null) return false;
    final text = raw.trim();
    final plus = text.indexOf('+');
    final core = plus >= 0 ? text.substring(0, plus) : text;
    return core.contains('-');
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    return build.compareTo(other.build);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;

  bool operator <(AppVersion other) => compareTo(other) < 0;

  bool operator >=(AppVersion other) => compareTo(other) >= 0;

  bool operator <=(AppVersion other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch &&
      build == other.build;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);

  /// 展示用的版本号（不含构建号）
  String get shortText => '$major.$minor.$patch';

  @override
  String toString() => build == 0 ? shortText : '$shortText+$build';
}
