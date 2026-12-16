/// 收藏状态，与 Bangumi `CollectionType` 一一对应
enum WatchStatus {
  wish(1, '想看'),
  done(2, '看过'),
  doing(3, '在看'),
  onHold(4, '搁置'),
  dropped(5, '抛弃');

  const WatchStatus(this.value, this.label);

  /// Bangumi CollectionType 数值
  final int value;
  final String label;

  static WatchStatus fromValue(int value) {
    return WatchStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => WatchStatus.doing,
    );
  }
}

/// 条目类型，与 Bangumi `SubjectType` 一一对应
enum SubjectKind {
  book(1, '书籍'),
  anime(2, '动画'),
  music(3, '音乐'),
  game(4, '游戏'),
  real(6, '三次元');

  const SubjectKind(this.value, this.label);

  final int value;
  final String label;

  static SubjectKind fromValue(int value) {
    return SubjectKind.values.firstWhere(
      (e) => e.value == value,
      orElse: () => SubjectKind.anime,
    );
  }
}

/// 章节类型
enum EpisodeKind {
  main(0, '本篇'),
  sp(1, '特别篇'),
  op(2, 'OP'),
  ed(3, 'ED'),
  pv(4, '预告'),
  mad(5, 'MAD'),
  other(6, '其他');

  const EpisodeKind(this.value, this.label);
  final int value;
  final String label;

  static EpisodeKind fromValue(int value) {
    return EpisodeKind.values.firstWhere(
      (e) => e.value == value,
      orElse: () => EpisodeKind.other,
    );
  }
}

/// 同步状态
enum SyncState {
  /// 与 Bangumi 一致
  synced(0),

  /// 本地有改动，尚未推送
  pending(1),

  /// 推送失败，等待重试
  failed(2);

  const SyncState(this.value);
  final int value;

  static SyncState fromValue(int value) {
    return SyncState.values.firstWhere(
      (e) => e.value == value,
      orElse: () => SyncState.pending,
    );
  }
}

/// Bangumi API 基础地址
const String kBangumiApiBase = 'https://api.bgm.tv';

/// 请求 UA（Bangumi 要求携带可识别的 User-Agent）
const String kUserAgent = 'bangumi_log/1.0 (Flutter; local-first watch log)';

/// 默认标签页顺序
const List<WatchStatus> kStatusOrder = [
  WatchStatus.doing,
  WatchStatus.wish,
  WatchStatus.done,
  WatchStatus.onHold,
  WatchStatus.dropped,
];

/// 更新检查使用的 GitHub 仓库（owner / repo）
const String kUpdateRepoOwner = 'by-yitong';
const String kUpdateRepoName = 'fanji';
