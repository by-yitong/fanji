import 'package:bangumi_log/core/layout.dart';
import 'package:bangumi_log/state/providers.dart';
import 'package:bangumi_log/ui/onboarding/onboarding_page.dart';
import 'package:bangumi_log/ui/widgets/layout_preview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('引导页五个步骤可完整走完且无溢出', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: const MaterialApp(home: OnboardingPage()),
      ),
    );

    for (var step = 0; step < 5; step++) {
      await tester.pumpAndSettle();
      if (step < 4) {
        expect(find.text('下一步'), findsOneWidget);
        await tester.tap(find.text('下一步'));
      }
    }
    await tester.pumpAndSettle();
    expect(find.text('开始使用'), findsOneWidget);

    // 走完后引导标记应已写入
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OnboardingPage)),
    );
    expect(container.read(settingsProvider).onboardingDone, isFalse);
    await tester.tap(find.text('开始使用'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).onboardingDone, isTrue);
  });

  testWidgets('四种首页布局预览都能渲染', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    for (final layout in HomeLayout.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutPicker(selected: layout, onChanged: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(layout.label), findsOneWidget);
    }
  });
}
