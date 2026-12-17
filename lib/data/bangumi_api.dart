import 'package:dio/dio.dart';

import '../core/constants.dart';
import 'models/bangumi_models.dart';

/// Bangumi API 异常
class BangumiException implements Exception {
  BangumiException(this.message, {this.statusCode, this.isAuthError = false});

  final String message;
  final int? statusCode;
  final bool isAuthError;

  @override
  String toString() => message;
}

/// Bangumi API 客户端
class BangumiApi {
  BangumiApi({Dio? dio}) : _dio = dio ?? _createDio();

  final Dio _dio;
  String? _token;

  String? get token => _token;

  set token(String? value) {
    _token = (value != null && value.trim().isNotEmpty) ? value.trim() : null;
  }

  bool get isAuthenticated => _token != null;

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: kBangumiApiBase,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: {
          'User-Agent': kUserAgent,
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    return dio;
  }

  Options get _authOptions => Options(
        headers: {
          if (_token != null) 'Authorization': 'Bearer $_token',
        },
      );

  /// 2xx 一律视为成功。
  ///
  /// Bangumi 的写接口（收藏、章节）受理成功时返回 **202 Accepted**（异步入队），
  /// 只判断 200 / 204 会把成功误判为失败。
  static bool _isSuccess(int? status) =>
      status != null && status >= 200 && status < 300;

  /// 带退避重试的请求。
  ///
  /// 可重试：429 限流、5xx、网络抖动；写接口额外容忍 404 / 409
  /// （收藏刚通过 202 异步入队，集合可能尚未创建完成）。
  Future<Response<dynamic>> _sendWithRetry(
    Future<Response<dynamic>> Function() send, {
    int attempts = 4,
    bool tolerateNotReady = false,
  }) async {
    var delay = const Duration(milliseconds: 600);
    for (var i = 0; ; i++) {
      try {
        final res = await send();
        final status = res.statusCode ?? 0;
        final last = i >= attempts - 1;
        final notReady =
            tolerateNotReady && (status == 404 || status == 409);
        if (!last && (status == 429 || notReady)) {
          await Future<void>.delayed(delay);
          delay *= 2;
          continue;
        }
        return res;
      } on DioException catch (e) {
        final status = e.response?.statusCode ?? 0;
        final retryable = e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError ||
            status >= 500;
        if (!retryable || i >= attempts - 1) rethrow;
        await Future<void>.delayed(delay);
        delay *= 2;
      }
    }
  }

  /// 统一错误转换
  BangumiException _wrap(DioException e) {
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return BangumiException(
        'Bangumi 账号授权失败，请检查 Access Token 是否有效',
        statusCode: status,
        isAuthError: true,
      );
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return BangumiException('请求超时，请检查网络后重试');
      case DioExceptionType.connectionError:
        return BangumiException('无法连接 Bangumi，请检查网络');
      default:
        final data = e.response?.data;
        if (data is Map && data['detail'] != null) {
          return BangumiException('Bangumi 返回错误：${data['detail']}');
        }
        return BangumiException('请求失败（${status ?? e.type.name}）');
    }
  }

  BangumiException _httpError(Response<dynamic> res) {
    final status = res.statusCode ?? 0;
    if (status == 401 || status == 403) {
      return BangumiException(
        'Bangumi 账号授权失败，请检查 Access Token 是否有效',
        statusCode: status,
        isAuthError: true,
      );
    }
    if (status == 429) {
      return BangumiException(
        'Bangumi 请求过于频繁，请稍后再试',
        statusCode: status,
      );
    }
    final data = res.data;
    String? detail;
    if (data is Map) {
      detail = data['detail']?.toString() ?? data['title']?.toString();
    } else if (data is String && data.isNotEmpty) {
      detail = data.length > 200 ? '${data.substring(0, 200)}…' : data;
    }
    return BangumiException(
      'Bangumi 返回错误（$status）${detail == null ? '' : '：$detail'}',
      statusCode: status,
    );
  }

  /// 搜索条目
  ///
  /// [types] 为条目类型过滤（2=动画，6=三次元），为空则搜索全部类型
  Future<List<BgmSubject>> searchSubjects({
    required String keyword,
    List<int> types = const [2],
    String sort = 'match',
    int limit = 24,
    int offset = 0,
  }) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return const [];
    try {
      final res = await _dio.post<dynamic>(
        '/v0/search/subjects',
        queryParameters: {'limit': limit, 'offset': offset},
        data: {
          'keyword': trimmed,
          'sort': sort,
          if (types.isNotEmpty)
            'filter': {
              'type': types,
            },
        },
      );
      if (res.statusCode != 200) throw _httpError(res);
      final data = (res.data as Map<String, dynamic>)['data'] as List? ?? [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(BgmSubject.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 按关键词 + 筛选条件浏览（用于「发现」页的推荐内容）
  ///
  /// Bangumi 搜索接口要求 keyword 必填，因此浏览时以标签名或类型词作为关键词
  Future<List<BgmSubject>> browseSubjects({
    required String keyword,
    List<int> types = const [2],
    String sort = 'heat',
    List<String> tags = const [],
    List<String> airDate = const [],
    List<String> rating = const [],
    int limit = 24,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/v0/search/subjects',
        queryParameters: {'limit': limit, 'offset': offset},
        data: {
          'keyword': keyword,
          'sort': sort,
          'filter': {
            if (types.isNotEmpty) 'type': types,
            if (tags.isNotEmpty) 'tag': tags,
            if (airDate.isNotEmpty) 'air_date': airDate,
            if (rating.isNotEmpty) 'rating': rating,
          },
        },
      );
      if (res.statusCode != 200) throw _httpError(res);
      final data = (res.data as Map<String, dynamic>)['data'] as List? ?? [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(BgmSubject.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 每日放送（周表）
  ///
  /// 使用 Bangumi 旧版接口 `GET /calendar`，返回 7 个星期分组
  Future<List<CalendarDay>> getCalendar() async {
    try {
      final res = await _dio.get<dynamic>('/calendar');
      if (res.statusCode != 200) throw _httpError(res);
      final data = res.data as List? ?? const [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(CalendarDay.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 条目详情
  Future<BgmSubject> getSubject(int subjectId) async {
    try {
      final res = await _dio.get<dynamic>(
        '/v0/subjects/$subjectId',
        options: _authOptions,
      );
      if (res.statusCode != 200) throw _httpError(res);
      return BgmSubject.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 条目下的章节列表
  Future<List<BgmEpisode>> getEpisodes(
    int subjectId, {
    int? type,
    int limit = 200,
  }) async {
    final result = <BgmEpisode>[];
    var offset = 0;
    try {
      while (true) {
        final res = await _dio.get<dynamic>(
          '/v0/episodes',
          queryParameters: {
            'subject_id': subjectId,
            'type': ?type,
            'limit': limit,
            'offset': offset,
          },
          options: _authOptions,
        );
        if (res.statusCode != 200) throw _httpError(res);
        final body = res.data as Map<String, dynamic>;
        final data = body['data'] as List? ?? [];
        if (data.isEmpty) break;
        result.addAll(
          data
              .whereType<Map<String, dynamic>>()
              .map(BgmEpisode.fromJson),
        );
        final total = (body['total'] as num?)?.toInt() ?? result.length;
        offset += data.length;
        if (result.length >= total || data.length < limit) break;
      }
      return result;
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 当前 Token 对应的用户
  Future<BgmUser> getMe() async {
    try {
      final res = await _dio.get<dynamic>('/v0/me', options: _authOptions);
      if (res.statusCode != 200) throw _httpError(res);
      return BgmUser.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 用户收藏列表（分页拉全）
  Future<List<BgmUserCollection>> getUserCollections(
    String username, {
    int? subjectType = 2,
    int? type,
    int limit = 50,
    void Function(int fetched, int total)? onProgress,
  }) async {
    final result = <BgmUserCollection>[];
    var offset = 0;
    try {
      while (true) {
        final res = await _dio.get<dynamic>(
          '/v0/users/$username/collections',
          queryParameters: {
            'subject_type': ?subjectType,
            'type': ?type,
            'limit': limit,
            'offset': offset,
          },
          options: _authOptions,
        );
        if (res.statusCode != 200) throw _httpError(res);
        final body = res.data as Map<String, dynamic>;
        final data = body['data'] as List? ?? [];
        if (data.isEmpty) break;
        result.addAll(
          data
              .whereType<Map<String, dynamic>>()
              .map(BgmUserCollection.fromJson),
        );
        final total = (body['total'] as num?)?.toInt() ?? result.length;
        onProgress?.call(result.length, total);
        offset += data.length;
        if (result.length >= total || data.length < limit) break;
      }
      return result;
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 新增或修改条目收藏
  ///
  /// 注意：`ep_status` 仅适用于书籍类条目，动画进度需通过 [patchEpisodes] 同步
  Future<void> updateCollection(
    int subjectId, {
    WatchStatus? status,
    int? rate,
    String? comment,
    List<String>? tags,
    bool? isPrivate,
  }) async {
    try {
      final res = await _sendWithRetry(
        () => _dio.post<dynamic>(
          '/v0/users/-/collections/$subjectId',
          data: {
            'type': ?status?.value,
            'rate': ?rate,
            'comment': ?comment,
            'tags': ?tags,
            'private': ?isPrivate,
          },
          options: _authOptions,
        ),
      );
      if (!_isSuccess(res.statusCode)) {
        throw _httpError(res);
      }
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 条目的章节收藏状态
  ///
  /// 收藏尚未创建时接口返回 404，这里视为「远端没有章节记录」返回空列表。
  Future<List<BgmEpisodeCollection>> getEpisodeCollections(
    int subjectId, {
    int limit = 1000,
  }) async {
    final result = <BgmEpisodeCollection>[];
    var offset = 0;
    try {
      while (true) {
        final res = await _dio.get<dynamic>(
          '/v0/users/-/collections/$subjectId/episodes',
          queryParameters: {'limit': limit, 'offset': offset},
          options: _authOptions,
        );
        if (res.statusCode == 404) return result;
        if (res.statusCode != 200) throw _httpError(res);
        final body = res.data as Map<String, dynamic>;
        final data = body['data'] as List? ?? [];
        if (data.isEmpty) break;
        result.addAll(
          data
              .whereType<Map<String, dynamic>>()
              .map(BgmEpisodeCollection.fromJson),
        );
        final total = (body['total'] as num?)?.toInt() ?? result.length;
        offset += data.length;
        if (result.length >= total || data.length < limit) break;
      }
      return result;
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 批量更新章节观看状态
  ///
  /// [type]：0 未收藏 / 1 想看 / 2 看过 / 3 抛弃
  Future<void> patchEpisodes(
    int subjectId, {
    required List<int> episodeIds,
    required int type,
  }) async {
    if (episodeIds.isEmpty) return;
    try {
      final res = await _sendWithRetry(
        () => _dio.patch<dynamic>(
          '/v0/users/-/collections/$subjectId/episodes',
          data: {'episode_id': episodeIds, 'type': type},
          options: _authOptions,
        ),
        tolerateNotReady: true,
      );
      if (!_isSuccess(res.statusCode)) {
        throw _httpError(res);
      }
    } on DioException catch (e) {
      throw _wrap(e);
    }
  }

  /// 用户头像等静态资源地址补全
  static String? normalizeImageUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('//')) return 'https:$url';
    if (url.startsWith('http://')) return url.replaceFirst('http://', 'https://');
    return url;
  }
}
