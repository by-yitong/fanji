import '../../core/constants.dart';

/// Bangumi 条目（搜索结果与详情共用）
class BgmSubject {
  const BgmSubject({
    required this.id,
    required this.type,
    required this.name,
    required this.nameCn,
    this.summary = '',
    this.date,
    this.platform,
    this.coverLarge,
    this.coverCommon,
    this.coverMedium,
    this.coverSmall,
    this.coverGrid,
    this.eps = 0,
    this.totalEpisodes = 0,
    this.volumes = 0,
    this.score = 0,
    this.rank = 0,
    this.tags = const [],
    this.metaTags = const [],
    this.nsfw = false,
    this.collectionTotal = 0,
  });

  final int id;
  final int type;
  final String name;
  final String nameCn;
  final String summary;
  final String? date;
  final String? platform;
  final String? coverLarge;
  final String? coverCommon;
  final String? coverMedium;
  final String? coverSmall;
  final String? coverGrid;

  /// 维基解析出的话数
  final int eps;

  /// 数据库中的章节数量
  final int totalEpisodes;
  final int volumes;
  final double score;
  final int rank;
  final List<String> tags;
  final List<String> metaTags;
  final bool nsfw;
  final int collectionTotal;

  SubjectKind get kind => SubjectKind.fromValue(type);

  /// 展示用标题：优先中文名
  String get displayName => nameCn.trim().isNotEmpty ? nameCn : name;

  /// 展示用副标题
  String get subName => nameCn.trim().isNotEmpty ? name : '';

  /// 优先取大图
  String? get cover =>
      coverLarge ?? coverCommon ?? coverMedium ?? coverSmall ?? coverGrid;

  /// 用于显示的总集数
  int get episodesCount => eps > 0 ? eps : totalEpisodes;

  /// 展示用评分文本
  String get scoreText => score > 0 ? score.toStringAsFixed(1) : '—';

  factory BgmSubject.fromJson(Map<String, dynamic> json) {
    final images = json['images'] as Map<String, dynamic>?;
    final rating = json['rating'] as Map<String, dynamic>?;
    final rawTags = json['tags'];
    final tags = <String>[];
    if (rawTags is List) {
      for (final t in rawTags) {
        if (t is Map && t['name'] != null) {
          tags.add(t['name'].toString());
        } else if (t is String) {
          tags.add(t);
        }
      }
    }
    final metaTags = (json['meta_tags'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    return BgmSubject(
      id: (json['id'] as num).toInt(),
      type: (json['type'] as num?)?.toInt() ?? 2,
      name: json['name']?.toString() ?? '',
      nameCn: json['name_cn']?.toString() ?? '',
      summary: json['summary']?.toString() ??
          json['short_summary']?.toString() ??
          '',
      date: json['date']?.toString() ?? json['air_date']?.toString(),
      platform: json['platform']?.toString(),
      coverLarge: images?['large']?.toString(),
      coverCommon: images?['common']?.toString(),
      coverMedium: images?['medium']?.toString(),
      coverSmall: images?['small']?.toString(),
      coverGrid: images?['grid']?.toString(),
      eps: (json['eps'] as num?)?.toInt() ?? 0,
      totalEpisodes: (json['total_episodes'] as num?)?.toInt() ?? 0,
      volumes: (json['volumes'] as num?)?.toInt() ?? 0,
      score: (rating?['score'] as num?)?.toDouble() ??
          (json['score'] as num?)?.toDouble() ??
          0,
      rank: (rating?['rank'] as num?)?.toInt() ??
          (json['rank'] as num?)?.toInt() ??
          0,
      tags: tags,
      metaTags: metaTags,
      nsfw: json['nsfw'] == true,
      collectionTotal: (json['collection_total'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 每日放送（周表）中的一天
class CalendarDay {
  const CalendarDay({
    required this.weekdayId,
    required this.weekdayCn,
    required this.items,
  });

  /// 1 = 周一 … 7 = 周日
  final int weekdayId;
  final String weekdayCn;
  final List<BgmSubject> items;

  factory CalendarDay.fromJson(Map<String, dynamic> json) {
    final weekday = json['weekday'] as Map<String, dynamic>?;
    final raw = json['items'] as List? ?? const [];
    return CalendarDay(
      weekdayId: (weekday?['id'] as num?)?.toInt() ?? 0,
      weekdayCn: weekday?['cn']?.toString() ?? '',
      items: raw
          .whereType<Map<String, dynamic>>()
          .map(BgmSubject.fromJson)
          .toList(),
    );
  }

  /// 本地缓存用的精简 JSON（保持 [CalendarDay.fromJson] 可解析的结构）
  Map<String, dynamic> toCacheJson() {
    return {
      'weekday': {'id': weekdayId, 'cn': weekdayCn},
      'items': [
        for (final s in items)
          {
            'id': s.id,
            'type': s.type,
            'name': s.name,
            'name_cn': s.nameCn,
            'summary': s.summary,
            'air_date': s.date,
            'eps': s.eps,
            'total_episodes': s.totalEpisodes,
            'images': {
              'large': s.coverLarge,
              'common': s.coverCommon,
              'medium': s.coverMedium,
              'small': s.coverSmall,
              'grid': s.coverGrid,
            },
            'rating': {'score': s.score, 'rank': s.rank},
            'tags': [
              for (final tag in s.tags) {'name': tag},
            ],
          },
      ],
    };
  }
}

/// Bangumi 章节
class BgmEpisode {
  const BgmEpisode({
    required this.id,
    required this.subjectId,
    required this.type,
    required this.name,
    required this.nameCn,
    required this.sort,
    this.ep,
    this.airdate,
    this.duration,
    this.durationSeconds = 0,
    this.desc = '',
  });

  final int id;
  final int subjectId;
  final int type;
  final String name;
  final String nameCn;
  final double sort;
  final double? ep;
  final String? airdate;
  final String? duration;
  final int durationSeconds;
  final String desc;

  EpisodeKind get kind => EpisodeKind.fromValue(type);

  String get displayName => nameCn.trim().isNotEmpty ? nameCn : name;

  /// 集数标签，如 "12"、"SP"
  String get sortLabel {
    if (type == 0) {
      final v = ep ?? sort;
      if (v == v.roundToDouble()) return v.toInt().toString();
      return v.toStringAsFixed(1);
    }
    return kind.label;
  }

  factory BgmEpisode.fromJson(Map<String, dynamic> json) {
    return BgmEpisode(
      id: (json['id'] as num).toInt(),
      subjectId: (json['subject_id'] as num?)?.toInt() ?? 0,
      type: (json['type'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      nameCn: json['name_cn']?.toString() ?? '',
      sort: (json['sort'] as num?)?.toDouble() ?? 0,
      ep: (json['ep'] as num?)?.toDouble(),
      airdate: json['airdate']?.toString(),
      duration: json['duration']?.toString(),
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      desc: json['desc']?.toString() ?? '',
    );
  }
}

/// Bangumi 用户
class BgmUser {
  const BgmUser({
    required this.id,
    required this.username,
    required this.nickname,
    this.sign = '',
    this.avatarLarge,
    this.avatarMedium,
    this.avatarSmall,
  });

  final int id;
  final String username;
  final String nickname;
  final String sign;
  final String? avatarLarge;
  final String? avatarMedium;
  final String? avatarSmall;

  String? get avatar => avatarLarge ?? avatarMedium ?? avatarSmall;

  String get displayName => nickname.trim().isNotEmpty ? nickname : username;

  factory BgmUser.fromJson(Map<String, dynamic> json) {
    final avatar = json['avatar'] as Map<String, dynamic>?;
    return BgmUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: json['username']?.toString() ?? '',
      nickname: json['nickname']?.toString() ?? '',
      sign: json['sign']?.toString() ?? '',
      avatarLarge: avatar?['large']?.toString(),
      avatarMedium: avatar?['medium']?.toString(),
      avatarSmall: avatar?['small']?.toString(),
    );
  }
}

/// 用户对单个条目的收藏（来自 Bangumi）
class BgmUserCollection {
  const BgmUserCollection({
    required this.subjectId,
    required this.subjectType,
    required this.type,
    this.rate = 0,
    this.comment = '',
    this.tags = const [],
    this.epStatus = 0,
    this.volStatus = 0,
    this.updatedAt,
    this.isPrivate = false,
    this.subject,
  });

  final int subjectId;
  final int subjectType;
  final int type;
  final int rate;
  final String comment;
  final List<String> tags;
  final int epStatus;
  final int volStatus;
  final DateTime? updatedAt;
  final bool isPrivate;
  final BgmSubject? subject;

  WatchStatus get status => WatchStatus.fromValue(type);

  factory BgmUserCollection.fromJson(Map<String, dynamic> json) {
    final rawUpdated = json['updated_at']?.toString();
    return BgmUserCollection(
      subjectId: (json['subject_id'] as num).toInt(),
      subjectType: (json['subject_type'] as num?)?.toInt() ?? 2,
      type: (json['type'] as num?)?.toInt() ?? 3,
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      comment: json['comment']?.toString() ?? '',
      tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ??
          const <String>[],
      epStatus: (json['ep_status'] as num?)?.toInt() ?? 0,
      volStatus: (json['vol_status'] as num?)?.toInt() ?? 0,
      updatedAt: rawUpdated == null ? null : DateTime.tryParse(rawUpdated),
      isPrivate: json['private'] == true,
      subject: json['subject'] is Map<String, dynamic>
          ? BgmSubject.fromJson(json['subject'] as Map<String, dynamic>)
          : null,
    );
  }
}

/// 章节观看状态（来自 Bangumi）
class BgmEpisodeCollection {
  const BgmEpisodeCollection({
    required this.episode,
    required this.type,
    this.updatedAt,
  });

  final BgmEpisode episode;

  /// 0 未收藏 / 1 想看 / 2 看过 / 3 抛弃
  final int type;
  final DateTime? updatedAt;

  bool get watched => type == 2;

  factory BgmEpisodeCollection.fromJson(Map<String, dynamic> json) {
    final ts = (json['updated_at'] as num?)?.toInt() ?? 0;
    return BgmEpisodeCollection(
      episode: BgmEpisode.fromJson(json['episode'] as Map<String, dynamic>),
      type: (json['type'] as num?)?.toInt() ?? 0,
      updatedAt: ts > 0
          ? DateTime.fromMillisecondsSinceEpoch(ts * 1000)
          : null,
    );
  }
}
