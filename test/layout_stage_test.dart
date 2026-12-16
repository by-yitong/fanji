import 'package:bangumi_log/core/layout.dart';
import 'package:bangumi_log/ui/widgets/layout_stage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('大预览 + 滑块胶囊：四种布局都能渲染且无溢出', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));

    for (final layout in HomeLayout.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutStagePicker(selected: layout, onChanged: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '布局 ${layout.name} 溢出');
      expect(find.text(layout.label), findsWidgets);
      expect(find.byType(SlidingCapsule<HomeLayout>), findsOneWidget);
    }
  });

  testWidgets('点击胶囊可切换布局', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    HomeLayout current = HomeLayout.standard;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutStagePicker(
                selected: current,
                onChanged: (l) => setState(() => current = l),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(current, HomeLayout.standard);

    await tester.tap(find.text('列表'));
    await tester.pumpAndSettle();
    expect(current, HomeLayout.list);

    await tester.tap(find.text('大海报'));
    await tester.pumpAndSettle();
    expect(current, HomeLayout.poster);
  });
}
