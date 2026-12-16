import 'dart:convert';

import '../core/constants.dart';
import 'bangumi_api.dart';
import 'db/app_database.dart';
import 'models/bangumi_models.dart';
import 'models/local_models.dart';

/// 番剧仓库：本地优先，联网仅用于补全资料与同步
class LibraryRepository {
  LibraryRepository({required this.db, required this.api});

  final AppDatabase db;
  final BangumiApi api;

  // ------------------------- 读取 -------------------------

  Future<List<WatchRecord>> loadRecords() => db.allRecords();

  Future<WatchRecord?> getRecord(int subjectId) => db.getRecord(subjectId);

  Future<List<EpisodeRecord>> getEpisodes(int subjectId) =>
      db.episodesOf(subjectId);

  Future<List<WatchLog>> loadLogs() => db.allLogs();

  // ------------------------- 写入 -------------------------

  /// 加入番剧
  Future<WatchRecord> addFromSubject(
    BgmSubject subject, {
    WatchStatus status = WatchStatus.doing,
  }) async {
    final existing = await db.getRecord(subject.id);
    if (existing != null) {
      final updated = existing.copyWith(status: status, updatedAt: DateTime.now());
      await db.upsertRecord(updated);
      return updated;
    }

    // 尽量补全详情（摘要、标签、评分）
    BgmSubject detailed = subject;
    try {
      detailed = await api.getSubject(subject.id);
    } catch (_) {
      // 离线时使用搜索结果中的信息
    }

    final record = WatchRecord.fromSubject(detailed, status: status);
    await db.upsertRecord(record);
    await _loadEpisodesFromRemote(record.subjectId);
    return (await db.getRecord(record.subjectId)) ?? record;
  }

  /// 删除记录
  Future<void> removeRecord(int subjectId) => db.deleteRecord(subjectId);

  /// 更新记录字段
  Future<WatchRecord?> updateRecord(
    int subjectId, {
    WatchStatus? status,
    int? myRate,
    String? myComment,
    List<String>? myTags,
    bool? isPrivate,
    int? watchedEpisodes,
    bool markSynced = false,
  }) async {
    final record = await db.getRecord(subjectId);
    if (record == null) return null;
    final updated = record.copyWith(
      status: status,
      myRate: myRate,
      myComment: myComment,
      myTags: myTags,
      isPrivate: isPrivate,
      watchedEpisodes: watchedEpisodes,
      updatedAt: DateTime.now(),
      syncState: markSynced ? SyncState.synced : SyncState.pending,
    );
    await db.upsertRecord(updated);
    return updated;
  }

  /// 拉取章节列表（保留已观看状态）
  Future<List<EpisodeRecord>> _loadEpisodesFromRemote(int subjectId) async {
    try {
      final remote = await api.getEpisodes(subjectId);
      if (remote.isEmpty) return await db.episodesOf(subjectId);
      final records = remote
          .map((e) => EpisodeRecord.fromBgm(e, watched: false))
          .toList();
      await db.mergeEpisodes(subjectId, records);
      await _recountWatched(subjectId);
      return await db.episodesOf(subjectId);
    } catch (_) {
      return await db.episodesOf(subjectId);
    }
  }

  /// 确保本地有章节列表
  Future<List<EpisodeRecord>> ensureEpisodes(
    int subjectId, {
    bool force = false,
  }) async {
    final local = await db.episodesOf(subjectId);
    if (local.isNotEmpty && !force) return local;
    return await _loadEpisodesFromRemote(subjectId);
  }

  /// 重新统计已看集数
  Future<WatchRecord?> _recountWatched(int subjectId) async {
    final record = await db.getRecord(subjectId);
    if (record == null) return null;
    final count = await db.watchedEpisodeCount(subjectId);
    final episodes = await db.episodesOf(subjectId);
    final hasMain = episodes.any((e) => e.type == 0);
    // 没有正篇章节数据时，保留手动进度
    final watched = hasMain ? count : record.watchedEpisodes;
    final lastWatched = episodes
        .where((e) => e.watched && e.watchedAt != null)
        .map((e) => e.watchedAt!)
        .fold<DateTime?>(null, (prev, cur) => prev == null || cur.isAfter(prev) ? cur : prev);
    final updated = record.copyWith(
      watchedEpisodes: watched,
      lastWatchedAt: lastWatched ?? record.lastWatchedAt,
    );
    await db.upsertRecord(updated);
    return updated;
  }

  /// 切换单集观看状态
  Future<WatchRecord?> setEpisodeWatched(
    int subjectId,
    int episodeId,
    bool watched,
  ) async {
    final now = DateTime.now();
    await db.setEpisodeWatched(episodeId, watched, at: now);
    await db.insertLog(
      WatchLog(
        id: 0,
        subjectId: subjectId,
        episodeId: episodeId,
        watchedAt: now,
        action: watched ? 1 : 0,
      ),
    );
    final record = await _recountWatched(subjectId);
    if (record == null) return null;
    final updated = record.copyWith(
      updatedAt: now,
      syncState: SyncState.pending,
      lastWatchedAt: watched ? now : record.lastWatchedAt,
    );
    await db.upsertRecord(updated);
    return await _autoCompleteStatus(updated);
  }

  /// 看下一集（正篇中第一个未看的章节）
  Future<WatchRecord?> watchNext(int subjectId) async {
    final episodes = await db.episodesOf(subjectId);
    final mainEpisodes = episodes.where((e) => e.type == 0).toList();
    if (mainEpisodes.isEmpty) {
      // 没有章节数据时手动 +1
      final record = await db.getRecord(subjectId);
      if (record == null) return null;
      final max = record.totalEpisodes > 0 ? record.totalEpisodes : 9999;
      if (record.watchedEpisodes >= max) return record;
      final now = DateTime.now();
      final updated = record.copyWith(
        watchedEpisodes: record.watchedEpisodes + 1,
        lastWatchedAt: now,
        updatedAt: now,
        syncState: SyncState.pending,
      );
      await db.upsertRecord(updated);
      await db.insertLog(
        WatchLog(
          id: 0,
          subjectId: subjectId,
          episodeId: 0,
          watchedAt: now,
          action: 1,
        ),
      );
      return await _autoCompleteStatus(updated);
    }
    final next = mainEpisodes.firstWhere(
      (e) => !e.watched,
      orElse: () => mainEpisodes.last,
    );
    if (next.watched) return db.getRecord(subjectId);
    return setEpisodeWatched(subjectId, next.id, true);
  }

  /// 看到指定集数（包含）
  Future<WatchRecord?> watchUpTo(int subjectId, double sort) async {
    final episodes = await db.episodesOf(subjectId);
    final targets = episodes
        .where((e) => e.type == 0 && !e.watched && e.sort <= sort)
        .map((e) => e.id)
        .toList();
    if (targets.isEmpty) return db.getRecord(subjectId);
    final now = DateTime.now();
    await db.setEpisodesWatched(targets, true, at: now);
    await db.insertLogs(
      targets
          .map(
            (id) => WatchLog(
              id: 0,
              subjectId: subjectId,
              episodeId: id,
              watchedAt: now,
              action: 1,
            ),
          )
          .toList(),
    );
    final record = await _recountWatched(subjectId);
    if (record == null) return null;
    final updated = record.copyWith(
      updatedAt: now,
      lastWatchedAt: now,
      syncState: SyncState.pending,
    );
    await db.upsertRecord(updated);
    return await _autoCompleteStatus(updated);
  }

  /// 直接把进度设为「已看到第 N 集」
  ///
  /// 按正篇章节的 sort 排序后，前 N 集标记为已看，其余取消标记。
  /// [count] 为 0 表示清空进度。
  Future<WatchRecord?> setProgressTo(int subjectId, int count) async {
    final episodes = await db.episodesOf(subjectId);
    final main = episodes.where((e) => e.type == 0).toList()
      ..sort((a, b) => a.sort.compareTo(b.sort));

    if (main.isEmpty) {
      // 没有章节数据时只改记录上的数字
      final record = await db.getRecord(subjectId);
      if (record == null) return null;
      final now = DateTime.now();
      final updated = record.copyWith(
        watchedEpisodes: count.clamp(0, record.totalEpisodes > 0 ? record.totalEpisodes : 9999),
        lastWatchedAt: count > 0 ? now : record.lastWatchedAt,
        updatedAt: now,
        syncState: SyncState.pending,
      );
      await db.upsertRecord(updated);
      return await _autoCompleteStatus(updated);
    }

    final target = count.clamp(0, main.length);
    final toWatch = <int>[];
    final toUnwatch = <int>[];
    for (var i = 0; i < main.length; i++) {
      final ep = main[i];
      if (i < target && !ep.watched) toWatch.add(ep.id);
      if (i >= target && ep.watched) toUnwatch.add(ep.id);
    }
    if (toWatch.isEmpty && toUnwatch.isEmpty) return db.getRecord(subjectId);

    final now = DateTime.now();
    await db.setEpisodesWatched(toWatch, true, at: now);
    await db.setEpisodesWatched(toUnwatch, false, at: now);
    await db.insertLogs([
      for (final id in toWatch)
        WatchLog(
          id: 0,
          subjectId: subjectId,
          episodeId: id,
          watchedAt: now,
          action: 1,
        ),
    ]);

    final record = await _recountWatched(subjectId);
    if (record == null) return null;
    final updated = record.copyWith(
      updatedAt: now,
      lastWatchedAt: toWatch.isNotEmpty ? now : record.lastWatchedAt,
      syncState: SyncState.pending,
    );
    await db.upsertRecord(updated);
    return await _autoCompleteStatus(updated);
  }

  /// 全部标记为已看 / 未看
  Future<WatchRecord?> setAllWatched(int subjectId, bool watched) async {
    final episodes = await db.episodesOf(subjectId);
    final main = episodes.where((e) => e.type == 0).toList();
    if (main.isEmpty) return db.getRecord(subjectId);
    final targets = main
        .where((e) => e.watched != watched)
        .map((e) => e.id)
        .toList();
    if (targets.isEmpty) return db.getRecord(subjectId);
    final now = DateTime.now();
    await db.setEpisodesWatched(targets, watched, at: now);
    await db.insertLogs(
      targets
          .map(
            (id) => WatchLog(
              id: 0,
              subjectId: subjectId,
              episodeId: id,
              watchedAt: now,
              action: watched ? 1 : 0,
            ),
          )
          .toList(),
    );
    final record = await _recountWatched(subjectId);
    if (record == null) return null;
    final updated = record.copyWith(
      updatedAt: now,
      lastWatchedAt: watched ? now : record.lastWatchedAt,
      syncState: SyncState.pending,
    );
    await db.upsertRecord(updated);
    return watched ? await _autoCompleteStatus(updated) : updated;
  }

  /// 看完全部自动转为「看过」
  Future<WatchRecord> _autoCompleteStatus(WatchRecord record) async {
    if (record.status == WatchStatus.doing &&
        record.totalEpisodes > 0 &&
        record.watchedEpisodes >= record.totalEpisodes) {
      final updated = record.copyWith(status: WatchStatus.done);
      await db.upsertRecord(updated);
      return updated;
    }
    return record;
  }

  /// 刷新条目资料
  Future<WatchRecord?> refreshMetadata(int subjectId) async {
    final record = await db.getRecord(subjectId);
    if (record == null) return null;
    try {
      final subject = await api.getSubject(subjectId);
      final updated = record.copyWith(
        name: subject.name,
        nameCn: subject.nameCn,
        coverUrl: subject.cover,
        summary: subject.summary,
        airDate: subject.date,
        platform: subject.platform,
        totalEpisodes: subject.episodesCount > 0
            ? subject.episodesCount
            : record.totalEpisodes,
        score: subject.score,
        rank: subject.rank,
        tags: subject.tags.isNotEmpty ? subject.tags : record.tags,
      );
      await db.upsertRecord(updated);
      await _loadEpisodesFromRemote(subjectId);
      return await db.getRecord(subjectId);
    } catch (_) {
      return record;
    }
  }

  // ------------------------- 示例数据 -------------------------

  /// 载入内置示例数据（仅用于离线体验界面）
  Future<void> loadSampleData() async {
    final now = DateTime.now();
    final samples = <WatchRecord>[
      WatchRecord(
        subjectId: -101,
        subjectType: 2,
        name: '葬送のフリーレン',
        nameCn: '葬送的芙莉莲',
        coverUrl: null,
        summary: '示例数据：勇者一行打倒魔王后，寿命悠长的精灵魔法使芙莉莲踏上理解人类的旅程。',
        airDate: '2023-09-29',
        platform: 'TV',
        totalEpisodes: 28,
        score: 8.7,
        rank: 12,
        tags: const ['奇幻', '公路', '治愈'],
        status: WatchStatus.doing,
        myRate: 9,
        myComment: '节奏很慢但很好看。',
        myTags: const ['年度最佳'],
        isPrivate: false,
        watchedEpisodes: 12,
        lastWatchedAt: now.subtract(const Duration(hours: 6)),
        addedAt: now.subtract(const Duration(days: 20)),
        updatedAt: now.subtract(const Duration(hours: 6)),
        syncState: SyncState.pending,
        isSample: true,
      ),
      WatchRecord(
        subjectId: -102,
        subjectType: 2,
        name: 'チ。」',
        nameCn: '败犬女主太多了！',
        coverUrl: null,
        summary: '示例数据：高中男生丰桥文也在一次餐厅偶遇中，被同校女生八奈见杏菜拉入「败犬」阵营。',
        airDate: '2024-07-14',
        platform: 'TV',
        totalEpisodes: 12,
        score: 8.0,
        rank: 88,
        tags: const ['校园', '青春', '搞笑'],
        status: WatchStatus.doing,
        myRate: 0,
        myComment: '',
        myTags: const [],
        isPrivate: false,
        watchedEpisodes: 5,
        lastWatchedAt: now.subtract(const Duration(days: 2)),
        addedAt: now.subtract(const Duration(days: 12)),
        updatedAt: now.subtract(const Duration(days: 2)),
        syncState: SyncState.pending,
        isSample: true,
      ),
      WatchRecord(
        subjectId: -103,
        subjectType: 2,
        name: '呪術廻戦',
        nameCn: '咒术回战',
        coverUrl: null,
        summary: '示例数据：高中生虎杖悠仁吞下特级咒物后，为祓除诅咒而加入咒术高专。',
        airDate: '2020-10-03',
        platform: 'TV',
        totalEpisodes: 24,
        score: 7.9,
        rank: 140,
        tags: const ['战斗', '奇幻', '热血'],
        status: WatchStatus.done,
        myRate: 8,
        myComment: '打戏很燃。',
        myTags: const [],
        isPrivate: false,
        watchedEpisodes: 24,
        lastWatchedAt: now.subtract(const Duration(days: 9)),
        addedAt: now.subtract(const Duration(days: 60)),
        updatedAt: now.subtract(const Duration(days: 9)),
        syncState: SyncState.pending,
        isSample: true,
      ),
      WatchRecord(
        subjectId: -104,
        subjectType: 2,
        name: 'ダンダダン',
        nameCn: '胆大党',
        coverUrl: null,
        summary: '示例数据：相信外星人的女生与相信幽灵的男生，为证明各自观点而展开的奇异冒险。',
        airDate: '2024-10-04',
        platform: 'TV',
        totalEpisodes: 12,
        score: 8.1,
        rank: 60,
        tags: const ['奇幻', '搞笑', '战斗'],
        status: WatchStatus.wish,
        myRate: 0,
        myComment: '',
        myTags: const [],
        isPrivate: false,
        watchedEpisodes: 0,
        lastWatchedAt: null,
        addedAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 5)),
        syncState: SyncState.pending,
        isSample: true,
      ),
      WatchRecord(
        subjectId: -105,
        subjectType: 2,
        name: 'のんのんびより',
        nameCn: '悠哉日常大王',
        coverUrl: null,
        summary: '示例数据：乡下小镇里四个性格各异的女孩的日常故事。',
        airDate: '2013-10-08',
        platform: 'TV',
        totalEpisodes: 12,
        score: 8.3,
        rank: 40,
        tags: const ['日常', '治愈', '乡村'],
        status: WatchStatus.onHold,
        myRate: 0,
        myComment: '',
        myTags: const [],
        isPrivate: false,
        watchedEpisodes: 4,
        lastWatchedAt: now.subtract(const Duration(days: 30)),
        addedAt: now.subtract(const Duration(days: 90)),
        updatedAt: now.subtract(const Duration(days: 30)),
        syncState: SyncState.pending,
        isSample: true,
      ),
    ];

    // 为示例条目生成章节，方便体验打勾与进度
    for (final record in samples) {
      await db.upsertRecord(record);
      final episodes = List<EpisodeRecord>.generate(
        record.totalEpisodes,
        (i) => EpisodeRecord(
          id: record.subjectId * 1000 - i - 1,
          subjectId: record.subjectId,
          type: 0,
          sort: (i + 1).toDouble(),
          ep: (i + 1).toDouble(),
          name: '第${i + 1}话',
          nameCn: '第 ${i + 1} 话',
          airdate: record.airDate,
          durationSeconds: 1440,
          watched: i < record.watchedEpisodes,
          watchedAt: i < record.watchedEpisodes
              ? now.subtract(Duration(days: record.watchedEpisodes - i))
              : null,
        ),
      );
      await db.replaceEpisodes(record.subjectId, episodes);
    }

    // 观看流水
    final logs = <WatchLog>[];
    for (final record in samples) {
      for (var i = 0; i < record.watchedEpisodes; i++) {
        logs.add(
          WatchLog(
            id: 0,
            subjectId: record.subjectId,
            episodeId: record.subjectId * 1000 - i - 1,
            watchedAt: now.subtract(
              Duration(days: record.watchedEpisodes - i, hours: i % 5),
            ),
            action: 1,
          ),
        );
      }
    }
    await db.insertLogs(logs);
  }

  // ------------------------- 备份 -------------------------

  Future<String> exportBackup() async {
    final data = await db.exportJson();
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<void> importBackup(String json) async {
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('备份文件格式不正确');
    }
    await db.importJson(decoded);
  }

  Future<void> clearAll() => db.clearAll();
}
