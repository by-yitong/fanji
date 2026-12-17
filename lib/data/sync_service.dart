import 'dart:async';

import '../core/constants.dart';
import 'bangumi_api.dart';
import 'db/app_database.dart';
import 'models/bangumi_models.dart';
import 'models/local_models.dart';

/// 同步进度
class SyncProgress {
  const SyncProgress({
    required this.stage,
    required this.current,
    required this.total,
    this.detail,
  });

  /// uploading / downloading / episodes
  final String stage;
  final int current;
  final int total;
  final String? detail;

  double get fraction => total <= 0 ? 0 : (current / total).clamp(0.0, 1.0);
}

/// 同步结果
class SyncResult {
  SyncResult({
    this.pushed = 0,
    this.pulled = 0,
    this.updated = 0,
    this.skipped = 0,
    this.failed = 0,
    List<String>? messages,
  }) : messages = messages ?? <String>[];

  int pushed;
  int pulled;
  int updated;
  int skipped;
  int failed;
  final List<String> messages;

  bool get hasError => failed > 0;

  String get summary {
    final parts = <String>[];
    if (pushed > 0) parts.add('上传 $pushed 条');
    if (pulled > 0) parts.add('新增 $pulled 条');
    if (updated > 0) parts.add('更新 $updated 条');
    if (skipped > 0) parts.add('保留本地 $skipped 条');
    if (failed > 0) parts.add('失败 $failed 条');
    return parts.isEmpty ? '没有需要同步的内容' : parts.join(' · ');
  }
}

/// 收藏已推送成功，但章节进度同步失败
class EpisodeSyncException implements Exception {
  EpisodeSyncException(this.name, this.message);

  final String name;
  final String message;

  @override
  String toString() => message;
}

/// 与 Bangumi 的双向同步
class SyncService {
  SyncService({required this.db, required this.api});

  final AppDatabase db;
  final BangumiApi api;

  static const Duration _throttle = Duration(milliseconds: 150);

  /// 推送单条记录
  Future<void> pushRecord(WatchRecord record) async {
    if (record.isSample || record.subjectId <= 0) {
      throw BangumiException('示例数据无法同步到 Bangumi');
    }

    await api.updateCollection(
      record.subjectId,
      status: record.status,
      rate: record.myRate,
      comment: record.myComment,
      tags: record.myTags,
      isPrivate: record.isPrivate,
    );

    // 动画进度必须通过章节接口同步
    final episodes = await db.episodesOf(record.subjectId);
    if (episodes.isNotEmpty) {
      try {
        final remote = await api.getEpisodeCollections(record.subjectId);
        final remoteWatched = remote
            .where((e) => e.type == 2)
            .map((e) => e.episode.id)
            .toSet();
        final localWatched =
            episodes.where((e) => e.watched).map((e) => e.id).toSet();
        final localIds = episodes.map((e) => e.id).toSet();

        final toWatch = localWatched.difference(remoteWatched).toList();
        final toUnwatch = remoteWatched
            .difference(localWatched)
            .where(localIds.contains)
            .toList();

        if (toWatch.isNotEmpty) {
          await api.patchEpisodes(
            record.subjectId,
            episodeIds: toWatch,
            type: 2,
          );
        }
        if (toUnwatch.isNotEmpty) {
          await api.patchEpisodes(
            record.subjectId,
            episodeIds: toUnwatch,
            type: 0,
          );
        }
      } on BangumiException catch (e) {
        // 收藏本身已推送成功，章节进度失败不应让整条记录变成「失败」
        if (e.isAuthError) rethrow;
        throw EpisodeSyncException(record.displayName, e.message);
      }
    }
  }

  /// 推送全部待同步记录
  Future<SyncResult> push({
    void Function(SyncProgress)? onProgress,
    bool onlyPending = true,
  }) async {
    final result = SyncResult();
    final records = await db.allRecords();
    final targets = records
        .where((r) => !r.isSample && r.subjectId > 0)
        .where((r) => !onlyPending || r.syncState != SyncState.synced)
        .toList();

    for (var i = 0; i < targets.length; i++) {
      final record = targets[i];
      onProgress?.call(
        SyncProgress(
          stage: 'uploading',
          current: i + 1,
          total: targets.length,
          detail: record.displayName,
        ),
      );
      try {
        await pushRecord(record);
        final synced = record.copyWith(
          syncState: SyncState.synced,
          remoteUpdatedAt: DateTime.now(),
        );
        await db.upsertRecord(synced);
        result.pushed++;
      } on EpisodeSyncException catch (e) {
        // 收藏已同步成功，仅章节进度失败：记为已推送，保留 pending 以便下次重试章节
        result.pushed++;
        result.messages.add('${e.name}：收藏已同步，章节进度未同步（${e.message}）');
        await db.upsertRecord(
          record.copyWith(
            syncState: SyncState.pending,
            remoteUpdatedAt: DateTime.now(),
          ),
        );
      } on BangumiException catch (e) {
        result.failed++;
        result.messages.add('${record.displayName}：${e.message}');
        await db.upsertRecord(
          record.copyWith(syncState: SyncState.failed),
        );
        if (e.isAuthError) rethrow;
      } catch (e) {
        result.failed++;
        result.messages.add('${record.displayName}：$e');
        await db.upsertRecord(
          record.copyWith(syncState: SyncState.failed),
        );
      }
      await Future<void>.delayed(_throttle);
    }
    return result;
  }

  /// 从 Bangumi 拉取收藏
  Future<SyncResult> pull({
    required String username,
    void Function(SyncProgress)? onProgress,
    bool withEpisodes = true,
  }) async {
    final result = SyncResult();
    final remote = <BgmUserCollection>[];

    for (final subjectType in [2, 6]) {
      try {
        final list = await api.getUserCollections(
          username,
          subjectType: subjectType,
          onProgress: (fetched, total) {
            onProgress?.call(
              SyncProgress(
                stage: 'downloading',
                current: fetched,
                total: total,
                detail: subjectType == 2 ? '动画' : '三次元',
              ),
            );
          },
        );
        remote.addAll(list);
      } on BangumiException catch (e) {
        if (e.isAuthError) rethrow;
        result.messages.add('拉取收藏失败：${e.message}');
      }
      await Future<void>.delayed(_throttle);
    }

    final toSyncEpisodes = <WatchRecord>[];

    for (var i = 0; i < remote.length; i++) {
      final item = remote[i];
      onProgress?.call(
        SyncProgress(
          stage: 'merging',
          current: i + 1,
          total: remote.length,
          detail: item.subject?.displayName,
        ),
      );

      final local = await db.getRecord(item.subjectId);
      if (local != null && local.syncState != SyncState.synced) {
        // 本地有未推送的改动，保留本地
        result.skipped++;
        continue;
      }

      BgmSubject? subject = item.subject;
      if (subject == null) {
        try {
          subject = await api.getSubject(item.subjectId);
        } catch (_) {
          continue;
        }
      }

      final now = DateTime.now();
      final record = WatchRecord(
        subjectId: item.subjectId,
        subjectType: item.subjectType,
        name: subject.name,
        nameCn: subject.nameCn,
        coverUrl: subject.cover,
        summary: subject.summary,
        airDate: subject.date,
        platform: subject.platform,
        totalEpisodes: subject.episodesCount > 0
            ? subject.episodesCount
            : (local?.totalEpisodes ?? 0),
        score: subject.score,
        rank: subject.rank,
        tags: subject.tags.isNotEmpty
            ? subject.tags
            : (local?.tags ?? const <String>[]),
        status: item.status,
        myRate: item.rate,
        myComment: item.comment,
        myTags: item.tags,
        isPrivate: item.isPrivate,
        watchedEpisodes: local?.watchedEpisodes ?? item.epStatus,
        lastWatchedAt: local?.lastWatchedAt,
        addedAt: local?.addedAt ?? now,
        updatedAt: item.updatedAt ?? now,
        syncState: SyncState.synced,
        remoteUpdatedAt: item.updatedAt,
      );

      await db.upsertRecord(record);
      if (local == null) {
        result.pulled++;
      } else {
        result.updated++;
      }
      toSyncEpisodes.add(record);
      await Future<void>.delayed(_throttle);
    }

    if (withEpisodes) {
      for (var i = 0; i < toSyncEpisodes.length; i++) {
        final record = toSyncEpisodes[i];
        onProgress?.call(
          SyncProgress(
            stage: 'episodes',
            current: i + 1,
            total: toSyncEpisodes.length,
            detail: record.displayName,
          ),
        );
        try {
          await _syncEpisodesFromRemote(record.subjectId);
        } catch (e) {
          result.messages.add('${record.displayName} 章节同步失败：$e');
        }
        await Future<void>.delayed(_throttle);
      }
    }

    return result;
  }

  /// 拉取条目章节与观看状态
  Future<void> _syncEpisodesFromRemote(int subjectId) async {
    final episodes = await api.getEpisodes(subjectId);
    final collections = await api.getEpisodeCollections(subjectId);
    final watchedIds = collections
        .where((e) => e.type == 2)
        .map((e) => e.episode.id)
        .toSet();
    final watchedAt = <int, DateTime>{};
    for (final c in collections) {
      if (c.type == 2 && c.updatedAt != null) {
        watchedAt[c.episode.id] = c.updatedAt!;
      }
    }

    if (episodes.isEmpty) {
      // 本地没有章节数据时，退回使用收藏中的 ep_status
      return;
    }

    final records = episodes
        .map(
          (e) => EpisodeRecord.fromBgm(
            e,
            watched: watchedIds.contains(e.id),
          ).copyWith(watchedAt: watchedAt[e.id]),
        )
        .toList();
    await db.replaceEpisodes(subjectId, records);

    final count = records.where((e) => e.watched && e.type == 0).length;
    final record = await db.getRecord(subjectId);
    if (record != null) {
      final lastWatched = watchedAt.values.isEmpty
          ? record.lastWatchedAt
          : watchedAt.values.reduce((a, b) => a.isAfter(b) ? a : b);
      await db.upsertRecord(
        record.copyWith(
          watchedEpisodes: count,
          lastWatchedAt: lastWatched,
          syncState: SyncState.synced,
        ),
      );
    }
  }

  /// 完整同步：先推送本地改动，再拉取远端收藏
  Future<SyncResult> syncAll({
    required String username,
    void Function(SyncProgress)? onProgress,
  }) async {
    final pushResult = await push(onProgress: onProgress);
    final pullResult = await pull(username: username, onProgress: onProgress);
    return SyncResult(
      pushed: pushResult.pushed,
      pulled: pullResult.pulled,
      updated: pullResult.updated,
      skipped: pushResult.skipped + pullResult.skipped,
      failed: pushResult.failed + pullResult.failed,
      messages: [...pushResult.messages, ...pullResult.messages],
    );
  }
}
