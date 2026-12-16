import 'dart:convert';

import '../../core/constants.dart';
import 'bangumi_models.dart';

/// 本地观看记录（番剧列表中的一条）
class WatchRecord {
  const WatchRecord({
    required this.subjectId,
    required this.subjectType,
    required this.name,
    required this.nameCn,
    required this.coverUrl,
    required this.summary,
    required this.airDate,
    required this.platform,
    required this.totalEpisodes,
    required this.score,
    required this.rank,
    required this.tags,
    required this.status,
    required this.myRate,
    required this.myComment,
    required this.myTags,
    required this.isPrivate,
    required this.watchedEpisodes,
    required this.lastWatchedAt,
    required this.addedAt,
    required this.updatedAt,
    required this.syncState,
    this.remoteUpdatedAt,
    this.isSample = false,
  });

  final int subjectId;
  final int subjectType;
  final String name;
  final String nameCn;
  final String? coverUrl;
  final String summary;
  final String? airDate;
  final String? platform;
  final int totalEpisodes;
  final double score;
  final int rank;
  final List<String> tags;
  final WatchStatus status;
  final int myRate;
  final String myComment;
  final List<String> myTags;
  final bool isPrivate;
  final int watchedEpisodes;
  final DateTime? lastWatchedAt;
  final DateTime addedAt;
  final DateTime updatedAt;
  final SyncState syncState;
  final DateTime? remoteUpdatedAt;

  /// 是否为内置示例数据
  final bool isSample;

  SubjectKind get kind => SubjectKind.fromValue(subjectType);

  String get displayName => nameCn.trim().isNotEmpty ? nameCn : name;

  String get subName => nameCn.trim().isNotEmpty ? name : '';

  /// 进度 0..1
  double get progress {
    if (totalEpisodes <= 0) return 0;
    return (watchedEpisodes / totalEpisodes).clamp(0.0, 1.0);
  }

  bool get isCompleted =>
      totalEpisodes > 0 && watchedEpisodes >= totalEpisodes;

  String get progressText => totalEpisodes > 0
      ? '$watchedEpisodes / $totalEpisodes'
      : '$watchedEpisodes';

  WatchRecord copyWith({
    int? subjectType,
    String? name,
    String? nameCn,
    String? coverUrl,
    String? summary,
    String? airDate,
    String? platform,
    int? totalEpisodes,
    double? score,
    int? rank,
    List<String>? tags,
    WatchStatus? status,
    int? myRate,
    String? myComment,
    List<String>? myTags,
    bool? isPrivate,
    int? watchedEpisodes,
    DateTime? lastWatchedAt,
    DateTime? addedAt,
    DateTime? updatedAt,
    SyncState? syncState,
    DateTime? remoteUpdatedAt,
    bool? isSample,
  }) {
    return WatchRecord(
      subjectId: subjectId,
      subjectType: subjectType ?? this.subjectType,
      name: name ?? this.name,
      nameCn: nameCn ?? this.nameCn,
      coverUrl: coverUrl ?? this.coverUrl,
      summary: summary ?? this.summary,
      airDate: airDate ?? this.airDate,
      platform: platform ?? this.platform,
      totalEpisodes: totalEpisodes ?? this.totalEpisodes,
      score: score ?? this.score,
      rank: rank ?? this.rank,
      tags: tags ?? this.tags,
      status: status ?? this.status,
      myRate: myRate ?? this.myRate,
      myComment: myComment ?? this.myComment,
      myTags: myTags ?? this.myTags,
      isPrivate: isPrivate ?? this.isPrivate,
      watchedEpisodes: watchedEpisodes ?? this.watchedEpisodes,
      lastWatchedAt: lastWatchedAt ?? this.lastWatchedAt,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncState: syncState ?? this.syncState,
      remoteUpdatedAt: remoteUpdatedAt ?? this.remoteUpdatedAt,
      isSample: isSample ?? this.isSample,
    );
  }

  /// 由 Bangumi 条目创建初始记录
  factory WatchRecord.fromSubject(
    BgmSubject subject, {
    WatchStatus status = WatchStatus.doing,
  }) {
    final now = DateTime.now();
    return WatchRecord(
      subjectId: subject.id,
      subjectType: subject.type,
      name: subject.name,
      nameCn: subject.nameCn,
      coverUrl: subject.cover,
      summary: subject.summary,
      airDate: subject.date,
      platform: subject.platform,
      totalEpisodes: subject.episodesCount,
      score: subject.score,
      rank: subject.rank,
      tags: subject.tags,
      status: status,
      myRate: 0,
      myComment: '',
      myTags: const [],
      isPrivate: false,
      watchedEpisodes: 0,
      lastWatchedAt: null,
      addedAt: now,
      updatedAt: now,
      syncState: SyncState.pending,
    );
  }

  Map<String, Object?> toRow() {
    return {
      'subject_id': subjectId,
      'subject_type': subjectType,
      'name': name,
      'name_cn': nameCn,
      'cover_url': coverUrl,
      'summary': summary,
      'air_date': airDate,
      'platform': platform,
      'total_episodes': totalEpisodes,
      'score': score,
      'rank': rank,
      'tags': jsonEncode(tags),
      'status': status.value,
      'my_rate': myRate,
      'my_comment': myComment,
      'my_tags': jsonEncode(myTags),
      'private': isPrivate ? 1 : 0,
      'watched_episodes': watchedEpisodes,
      'last_watched_at': lastWatchedAt?.millisecondsSinceEpoch,
      'added_at': addedAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'sync_state': syncState.value,
      'remote_updated_at': remoteUpdatedAt?.millisecondsSinceEpoch,
      'is_sample': isSample ? 1 : 0,
    };
  }

  factory WatchRecord.fromRow(Map<String, Object?> row) {
    List<String> parseTags(Object? raw) {
      if (raw is! String || raw.isEmpty) return const [];
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
      return const [];
    }

    DateTime? parseTime(Object? raw) {
      if (raw is int && raw > 0) {
        return DateTime.fromMillisecondsSinceEpoch(raw);
      }
      return null;
    }

    return WatchRecord(
      subjectId: (row['subject_id'] as num).toInt(),
      subjectType: (row['subject_type'] as num?)?.toInt() ?? 2,
      name: row['name']?.toString() ?? '',
      nameCn: row['name_cn']?.toString() ?? '',
      coverUrl: row['cover_url']?.toString(),
      summary: row['summary']?.toString() ?? '',
      airDate: row['air_date']?.toString(),
      platform: row['platform']?.toString(),
      totalEpisodes: (row['total_episodes'] as num?)?.toInt() ?? 0,
      score: (row['score'] as num?)?.toDouble() ?? 0,
      rank: (row['rank'] as num?)?.toInt() ?? 0,
      tags: parseTags(row['tags']),
      status: WatchStatus.fromValue((row['status'] as num?)?.toInt() ?? 3),
      myRate: (row['my_rate'] as num?)?.toInt() ?? 0,
      myComment: row['my_comment']?.toString() ?? '',
      myTags: parseTags(row['my_tags']),
      isPrivate: (row['private'] as num?)?.toInt() == 1,
      watchedEpisodes: (row['watched_episodes'] as num?)?.toInt() ?? 0,
      lastWatchedAt: parseTime(row['last_watched_at']),
      addedAt: parseTime(row['added_at']) ?? DateTime.now(),
      updatedAt: parseTime(row['updated_at']) ?? DateTime.now(),
      syncState: SyncState.fromValue((row['sync_state'] as num?)?.toInt() ?? 1),
      remoteUpdatedAt: parseTime(row['remote_updated_at']),
      isSample: (row['is_sample'] as num?)?.toInt() == 1,
    );
  }
}

/// 本地章节
class EpisodeRecord {
  const EpisodeRecord({
    required this.id,
    required this.subjectId,
    required this.type,
    required this.sort,
    required this.name,
    required this.nameCn,
    required this.watched,
    this.ep,
    this.airdate,
    this.durationSeconds = 0,
    this.watchedAt,
  });

  final int id;
  final int subjectId;
  final int type;
  final double sort;
  final double? ep;
  final String name;
  final String nameCn;
  final String? airdate;
  final int durationSeconds;
  final bool watched;
  final DateTime? watchedAt;

  EpisodeKind get kind => EpisodeKind.fromValue(type);

  String get displayName => nameCn.trim().isNotEmpty ? nameCn : name;

  String get sortLabel {
    if (type == 0) {
      final v = ep ?? sort;
      if (v == v.roundToDouble()) return v.toInt().toString();
      return v.toStringAsFixed(1);
    }
    return kind.label;
  }

  EpisodeRecord copyWith({
    int? type,
    double? sort,
    double? ep,
    String? name,
    String? nameCn,
    String? airdate,
    int? durationSeconds,
    bool? watched,
    DateTime? watchedAt,
    bool clearWatchedAt = false,
  }) {
    return EpisodeRecord(
      id: id,
      subjectId: subjectId,
      type: type ?? this.type,
      sort: sort ?? this.sort,
      ep: ep ?? this.ep,
      name: name ?? this.name,
      nameCn: nameCn ?? this.nameCn,
      airdate: airdate ?? this.airdate,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      watched: watched ?? this.watched,
      watchedAt: clearWatchedAt ? null : (watchedAt ?? this.watchedAt),
    );
  }

  factory EpisodeRecord.fromBgm(BgmEpisode e, {bool watched = false}) {
    return EpisodeRecord(
      id: e.id,
      subjectId: e.subjectId,
      type: e.type,
      sort: e.sort,
      ep: e.ep,
      name: e.name,
      nameCn: e.nameCn,
      airdate: e.airdate,
      durationSeconds: e.durationSeconds,
      watched: watched,
    );
  }

  Map<String, Object?> toRow() => {
        'id': id,
        'subject_id': subjectId,
        'type': type,
        'sort': sort,
        'ep': ep,
        'name': name,
        'name_cn': nameCn,
        'airdate': airdate,
        'duration_seconds': durationSeconds,
        'watched': watched ? 1 : 0,
        'watched_at': watchedAt?.millisecondsSinceEpoch,
      };

  factory EpisodeRecord.fromRow(Map<String, Object?> row) {
    return EpisodeRecord(
      id: (row['id'] as num).toInt(),
      subjectId: (row['subject_id'] as num).toInt(),
      type: (row['type'] as num?)?.toInt() ?? 0,
      sort: (row['sort'] as num?)?.toDouble() ?? 0,
      ep: (row['ep'] as num?)?.toDouble(),
      name: row['name']?.toString() ?? '',
      nameCn: row['name_cn']?.toString() ?? '',
      airdate: row['airdate']?.toString(),
      durationSeconds: (row['duration_seconds'] as num?)?.toInt() ?? 0,
      watched: (row['watched'] as num?)?.toInt() == 1,
      watchedAt: (row['watched_at'] as num?) != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (row['watched_at'] as num).toInt(),
            )
          : null,
    );
  }
}

/// 观看流水，用于统计
class WatchLog {
  const WatchLog({
    required this.id,
    required this.subjectId,
    required this.episodeId,
    required this.watchedAt,
    required this.action,
  });

  final int id;
  final int subjectId;
  final int episodeId;
  final DateTime watchedAt;

  /// 1 = 看过，0 = 取消
  final int action;

  bool get isWatch => action == 1;

  Map<String, Object?> toRow() => {
        'id': id,
        'subject_id': subjectId,
        'episode_id': episodeId,
        'watched_at': watchedAt.millisecondsSinceEpoch,
        'action': action,
      };

  factory WatchLog.fromRow(Map<String, Object?> row) {
    return WatchLog(
      id: (row['id'] as num?)?.toInt() ?? 0,
      subjectId: (row['subject_id'] as num).toInt(),
      episodeId: (row['episode_id'] as num?)?.toInt() ?? 0,
      watchedAt: DateTime.fromMillisecondsSinceEpoch(
        (row['watched_at'] as num).toInt(),
      ),
      action: (row['action'] as num?)?.toInt() ?? 1,
    );
  }
}
