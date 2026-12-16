import 'package:bangumi_log/ui/widgets/color_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('拾色器：可输入色值并返回所选颜色', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    Color? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showColorPickerDialog(
                    context,
                    initial: const Color(0xFFFF6699),
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('自选主题色'), findsOneWidget);
    // 初始色值应回填
    expect(find.text('#FF6699'), findsOneWidget);

    // 输入新色值
    await tester.enterText(find.byType(TextField), '#12B886');
    await tester.pump();
    expect(find.text('请输入 6 位十六进制颜色，如 #FF6699'), findsNothing);

    await tester.tap(find.text('使用这个颜色'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(result, const Color(0xFF12B886));
  });

  testWidgets('拾色器：非法色值给出提示且不崩溃', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showColorPickerDialog(
                  context,
                  initial: const Color(0xFFFF6699),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('请输入 6 位十六进制颜色，如 #FF6699'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 取消不返回颜色
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('自选主题色'), findsNothing);
  });
}
