import 'package:bangumi_log/data/models/bangumi_models.dart';
import 'package:bangumi_log/data/models/local_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('条目 JSON 解析', () {
    final subject = BgmSubject.fromJson({
      'id': 8,
      'type': 2,
      'name': 'テスト',
      'name_cn': '测试',
      'summary': '简介',
      'eps': 12,
      'total_episodes': 12,
      'images': {'large': 'https://example.invalid/large.jpg'},
      'rating': {'score': 8.5, 'rank': 10},
      'tags': [
        {'name': '奇幻', 'count': 100},
      ],
    });

    expect(subject.id, 8);
    expect(subject.displayName, '测试');
    expect(subject.cover, 'https://example.invalid/large.jpg');
    expect(subject.score, 8.5);
    expect(subject.tags, ['奇幻']);
    expect(subject.episodesCount, 12);
  });

  test('记录行读写', () {
    final record = WatchRecord.fromSubject(
      BgmSubject.fromJson({
        'id': 42,
        'type': 2,
        'name': 'name',
        'name_cn': '中文名',
        'eps': 24,
      }),
    );
    final restored = WatchRecord.fromRow(record.toRow());
    expect(restored.subjectId, 42);
    expect(restored.displayName, '中文名');
    expect(restored.totalEpisodes, 24);
    expect(restored.status.value, 3);
  });

  test('周表 JSON 解析与缓存往返', () {
    final raw = {
      'weekday': {'en': 'Mon', 'cn': '星期一', 'ja': '月耀日', 'id': 1},
      'items': [
        {
          'id': 326,
          'url': 'http://bgm.tv/subject/326',
          'type': 2,
          'name': '宇宙よりも遠い場所',
          'name_cn': '比宇宙更远的地方',
          'summary': '简介',
          'air_date': '2018-01-02',
          'air_weekday': 2,
          'rating': {'total': 10, 'count': 3000, 'score': 8.4},
          'rank': 55,
          'images': {
            'large': 'https://example.invalid/large.jpg',
            'common': 'https://example.invalid/common.jpg',
            'medium': 'https://example.invalid/medium.jpg',
            'small': 'https://example.invalid/small.jpg',
            'grid': 'https://example.invalid/grid.jpg',
          },
          'collection_total': 20000,
        },
      ],
    };

    final day = CalendarDay.fromJson(raw);
    expect(day.weekdayId, 1);
    expect(day.weekdayCn, '星期一');
    expect(day.items.length, 1);

    final subject = day.items.first;
    expect(subject.id, 326);
    expect(subject.displayName, '比宇宙更远的地方');
    expect(subject.date, '2018-01-02');
    expect(subject.score, 8.4);
    expect(subject.rank, 55);
    expect(subject.cover, 'https://example.invalid/large.jpg');

    // 缓存写回后再解析，结果应一致
    final restored = CalendarDay.fromJson(day.toCacheJson());
    expect(restored.weekdayId, 1);
    expect(restored.items.first.id, 326);
    expect(restored.items.first.displayName, '比宇宙更远的地方');
    expect(restored.items.first.cover, 'https://example.invalid/large.jpg');
    expect(restored.items.first.score, 8.4);
  });
}
