import 'package:bangumi_log/data/models/release_models.dart';
import 'package:bangumi_log/state/providers.dart';
import 'package:bangumi_log/state/update_provider.dart';
import 'package:bangumi_log/ui/update/update_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _asset = ReleaseAsset(
  name: 'fanji-arm64-v8a.apk',
  downloadUrl: 'https://example.com/fanji-arm64-v8a.apk',
  size: 22216704,
);

const _release = ReleaseInfo(
  tagName: 'v1.4.0',
  name: '番迹 1.4.0',
  body: '## 更新内容\n\n- 新增**在线更新**\n- 修复若干问题',
  htmlUrl: 'https://github.com/by-yitong/fanji/releases/tag/v1.4.0',
  publishedAt: null,
  assets: [_asset],
);

/// 固定状态的控制器，避免测试里真的发网络请求
class _FakeUpdateController extends UpdateController {
  _FakeUpdateController(this._fixed);

  final UpdateState _fixed;

  @override
  UpdateState build() => _fixed;
}

Future<void> _pump(WidgetTester tester, UpdateState state) async {
  await tester.binding.setSurfaceSize(const Size(420, 760));
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        updateProvider.overrideWith(() => _FakeUpdateController(state)),
      ],
      child: const MaterialApp(home: Scaffold(body: UpdateDialog())),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('发现新版本：显示版本对比、Markdown 说明与下载按钮', (tester) async {
    await _pump(
      tester,
      const UpdateState(
        phase: UpdatePhase.available,
        currentVersion: null,
        release: _release,
        asset: _asset,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('下载更新'), findsOneWidget);
    expect(find.text('忽略此版本'), findsOneWidget);
    // Markdown 标题被渲染
    expect(find.text('更新内容'), findsOneWidget);
    // 粗体片段存在（**在线更新**）
    expect(find.textContaining('在线更新'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下载中：显示进度百分比与取消按钮', (tester) async {
    await _pump(
      tester,
      const UpdateState(
        phase: UpdatePhase.downloading,
        release: _release,
        asset: _asset,
        downloaded: 11108352,
        total: 22216704,
        speed: 2097152,
      ),
    );
    await tester.pump();

    expect(find.text('正在下载'), findsOneWidget);
    expect(find.text('50%'), findsWidgets);
    expect(find.text('2.0 MB/s'), findsOneWidget);
    expect(find.text('取消下载'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下载完成：显示立即安装', (tester) async {
    await _pump(
      tester,
      const UpdateState(
        phase: UpdatePhase.ready,
        release: _release,
        asset: _asset,
        downloaded: 22216704,
        total: 22216704,
        filePath: '/tmp/fanji.apk',
      ),
    );
    await tester.pump();

    expect(find.text('下载完成'), findsOneWidget);
    expect(find.text('立即安装'), findsOneWidget);
    expect(find.text('稍后安装'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('出错时显示原因与重试入口', (tester) async {
    await _pump(
      tester,
      const UpdateState(
        phase: UpdatePhase.error,
        release: _release,
        error: '无法连接到 GitHub，请检查网络',
      ),
    );
    await tester.pump();

    expect(find.text('无法连接到 GitHub，请检查网络'), findsOneWidget);
    expect(find.text('重新下载'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('没有安装包时引导去 GitHub 下载', (tester) async {
    await _pump(
      tester,
      const UpdateState(
        phase: UpdatePhase.available,
        release: ReleaseInfo(
          tagName: 'v1.4.0',
          name: '',
          body: '',
          htmlUrl: 'https://github.com/by-yitong/fanji/releases/tag/v1.4.0',
          assets: [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('去 GitHub 下载'), findsOneWidget);
    expect(find.text('这个版本没有填写更新说明'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
