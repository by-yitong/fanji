import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bangumi_log/core/constants.dart';
import 'package:bangumi_log/data/bangumi_api.dart';

/// 用拦截器按固定状态码应答，便于验证状态码处理
Dio _dioWith(
  int statusCode, {
  dynamic body,
  List<int>? sequence,
  void Function(int callIndex)? onCall,
}) {
  var call = 0;
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example.test',
      validateStatus: (s) => s != null && s < 500,
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final index = call++;
        onCall?.call(index);
        final code = sequence != null
            ? sequence[index.clamp(0, sequence.length - 1)]
            : statusCode;
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: code,
            data: body,
          ),
        );
      },
    ),
  );
  return dio;
}

void main() {
  group('写接口状态码', () {
    test('收藏更新返回 202 视为成功', () async {
      final api = BangumiApi(dio: _dioWith(202));
      await expectLater(
        api.updateCollection(1, status: WatchStatus.doing),
        completes,
      );
    });

    test('收藏更新返回 204 / 200 仍视为成功', () async {
      for (final code in [200, 204]) {
        final api = BangumiApi(dio: _dioWith(code));
        await expectLater(
          api.updateCollection(1, status: WatchStatus.doing),
          completes,
          reason: '$code 应视为成功',
        );
      }
    });

    test('收藏更新返回 400 抛出 BangumiException', () async {
      final api = BangumiApi(
        dio: _dioWith(400, body: {'detail': '参数错误'}),
      );
      await expectLater(
        api.updateCollection(1, status: WatchStatus.doing),
        throwsA(
          isA<BangumiException>().having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('章节批量更新返回 202 视为成功', () async {
      final api = BangumiApi(dio: _dioWith(202));
      await expectLater(
        api.patchEpisodes(1, episodeIds: [10, 11], type: 2),
        completes,
      );
    });

    test('401 标记为授权错误', () async {
      final api = BangumiApi(dio: _dioWith(401));
      await expectLater(
        api.updateCollection(1, status: WatchStatus.doing),
        throwsA(
          isA<BangumiException>().having((e) => e.isAuthError, 'isAuthError', true),
        ),
      );
    });
  });

  group('重试', () {
    test('429 会重试后成功', () async {
      final api = BangumiApi(dio: _dioWith(0, sequence: [429, 429, 202]));
      await expectLater(
        api.updateCollection(1, status: WatchStatus.doing),
        completes,
      );
    });

    test('章节更新遇到 404（集合未就绪）会重试后成功', () async {
      var calls = 0;
      final api = BangumiApi(
        dio: _dioWith(0, sequence: [404, 202], onCall: (_) => calls++),
      );
      await expectLater(
        api.patchEpisodes(1, episodeIds: [10], type: 2),
        completes,
      );
      expect(calls, greaterThan(1), reason: '应当发生重试');
    });

    test('持续 400 不重试', () async {
      var calls = 0;
      final api = BangumiApi(
        dio: _dioWith(400, body: {'detail': 'bad'}, onCall: (_) => calls++),
      );
      await expectLater(
        api.updateCollection(1, status: WatchStatus.doing),
        throwsA(isA<BangumiException>()),
      );
      expect(calls, 1, reason: '客户端错误不应重试');
    });
  });

  group('章节收藏读取', () {
    test('404 视为远端无章节记录，返回空列表', () async {
      final api = BangumiApi(dio: _dioWith(404));
      final result = await api.getEpisodeCollections(1);
      expect(result, isEmpty);
    });
  });
}
