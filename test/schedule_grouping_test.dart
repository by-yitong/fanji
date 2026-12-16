import 'package:bangumi_log/core/constants.dart';
import 'package:bangumi_log/data/models/bangumi_models.dart';
import 'package:bangumi_log/data/models/local_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// 与周表页一致的星期推算逻辑
int? weekdayOfAirDate(String? airDate) {
  if (airDate == null || airDate.trim().isEmpty) return null;
  final date = DateTime.tryParse(airDate.trim());
  if (date == null) return null;
  return date.weekday;
}

WatchRecord record({int id = 1, String? airDate}) {
  final now = DateTime(2026, 12, 17);
  return WatchRecord(
    subjectId: id,
    subjectType: 2,
    name: 'name',
    nameCn: '中文名',
    coverUrl: null,
    summary: '',
    airDate: airDate,
    platform: null,
    totalEpisodes: 12,
    score: 8,
    rank: 0,
    tags: const [],
    status: WatchStatus.doing,
    myRate: 0,
    myComment: '',
    myTags: const [],
    isPrivate: false,
    watchedEpisodes: 3,
    lastWatchedAt: now,
    addedAt: now,
    updatedAt: now,
    syncState: SyncState.synced,
  );
}

void main() {
  group('周表按星期分组', () {
    test('在播番剧优先用周表数据定星期', () {
      final days = [
        CalendarDay.fromJson({
          'weekday': {'id': 5, 'cn': '星期五'},
          'items': [
            {'id': 100, 'type': 2, 'name': 'A'},
          ],
        }),
      ];
      final calendarWeekday = <int, int>{};
      for (final d in days) {
        for (final s in d.items) {
          calendarWeekday[s.id] = d.weekdayId;
        }
      }

      final r = record(id: 100, airDate: '2026-10-05'); // 周一
      final weekday = calendarWeekday[r.subjectId] ?? weekdayOfAirDate(r.airDate);
      expect(weekday, 5, reason: '周表里的星期应优先于首播日期推算');
    });

    test('不在周表里的番剧按首播日期推算星期', () {
      // 2026-12-14 是周一
      expect(weekdayOfAirDate('2026-12-14'), 1);
      // 2026-12-20 是周日
      expect(weekdayOfAirDate('2026-12-20'), 7);
    });

    test('缺少或非法日期返回 null（归入「无法确定更新日」）', () {
      expect(weekdayOfAirDate(null), isNull);
      expect(weekdayOfAirDate(''), isNull);
      expect(weekdayOfAirDate('   '), isNull);
      expect(weekdayOfAirDate('待定'), isNull);
    });

    test('分组结果覆盖全部 7 天且不丢记录', () {
      final records = [
        record(id: 1, airDate: '2026-12-14'), // 周一
        record(id: 2, airDate: '2026-12-18'), // 周五
        record(id: 3, airDate: null), // 未知
      ];
      final mineByWeekday = <int, List<WatchRecord>>{
        for (var i = 1; i <= 7; i++) i: <WatchRecord>[],
      };
      final undated = <WatchRecord>[];
      for (final r in records) {
        final weekday = weekdayOfAirDate(r.airDate);
        if (weekday == null) {
          undated.add(r);
        } else {
          mineByWeekday[weekday]!.add(r);
        }
      }

      expect(mineByWeekday[1]!.length, 1);
      expect(mineByWeekday[5]!.length, 1);
      expect(undated.length, 1);
      final total = mineByWeekday.values.fold<int>(0, (a, b) => a + b.length);
      expect(total + undated.length, records.length);
    });
  });
}
