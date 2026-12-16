import 'package:bangumi_log/data/models/bangumi_models.dart';
import 'package:bangumi_log/data/models/local_models.dart';
import 'package:bangumi_log/ui/library/library_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

WatchRecord _record() {
  final base = WatchRecord.fromSubject(
    BgmSubject.fromJson({
      'id': 302286,
      'type': 2,
      'name': 'ダンダダン',
      'name_cn': '胆大党',
      'eps': 12,
      'date': '2024-10-04',
      'rating': {'score': 8.1, 'rank': 60},
      'tags': [
        {'name': '奇幻'},
      ],
    }),
  );
  return base.copyWith(
    platform: 'TV',
    watchedEpisodes: 10,
    totalEpisodes: 12,
    myRate: 8,
    lastWatchedAt: DateTime.now().subtract(const Duration(days: 1)),
  );
}

void main() {
  const sizes = <String, Size>{
    'poster': Size(153, 273),
    'standard': Size(97, 173),
    'compact': Size(69.5, 124),
  };

  for (final entry in sizes.entries) {
    testWidgets('卡片 ${entry.key} 尺寸无溢出', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 400));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFFF7F7FA),
            body: Center(
              child: SizedBox(
                width: entry.value.width,
                height: entry.value.height,
                child: RecordCard(
                  record: _record(),
                  onTap: () {},
                  onWatchNext: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
