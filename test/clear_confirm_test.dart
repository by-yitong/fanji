import 'package:bangumi_log/ui/settings/settings_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('清空数据弹窗：必须输入确认词才能继续', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
    );

    final ctx = tester.element(find.byType(Scaffold));
    showDialog<bool>(
      context: ctx,
      builder: (_) => const ClearConfirmDialog(recordCount: 3, logCount: 12),
    );
    // 输入框光标会持续闪烁，不能用 pumpAndSettle
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('清空全部数据'), findsOneWidget);

    final confirmButton = find.widgetWithText(FilledButton, '确认清空');
    expect(confirmButton, findsOneWidget);

    // 未输入时按钮禁用
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    // 输入不完整的词仍禁用
    await tester.enterText(find.byType(TextField), '清');
    await tester.pump();
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '清空全部');
    await tester.pump();
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    // 输入正确确认词后启用
    await tester.enterText(find.byType(TextField), '清空');
    await tester.pump();
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNotNull);

    // 取消可正常关闭弹窗
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('清空全部数据'), findsNothing);
  });
}
