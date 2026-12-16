import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';
import 'detail/detail_page.dart';
import 'library/library_page.dart';
import 'schedule/schedule_page.dart';
import 'settings/settings_page.dart';
import 'stats/stats_page.dart';

/// 底部导航框架
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late int _index = _initialTab();

  static const _pages = [
    LibraryPage(),
    SchedulePage(),
    StatsPage(),
    SettingsPage(),
  ];

  static int _initialTab() {
    final raw = Uri.base.queryParameters['tab'];
    final value = int.tryParse(raw ?? '');
    if (value == null || value < 0 || value > 3) return 0;
    return value;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startup());
  }

  Future<void> _startup() async {
    final params = Uri.base.queryParameters;

    // 预览用：URL 带 ?demo=1 时自动载入示例数据
    if (params['demo'] == '1') {
      final records = ref.read(libraryProvider).value ?? const [];
      if (records.isEmpty) {
        await ref.read(libraryProvider.notifier).loadSampleData();
      }
    }

    // 深链：?subject=<id> 直接打开条目详情
    final subjectId = int.tryParse(params['subject'] ?? '');
    if (subjectId != null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetailPage(subjectId: subjectId)),
      );
      return;
    }

    // 启动时自动同步
    final settings = ref.read(settingsProvider);
    if (settings.isLoggedIn && settings.autoSync) {
      await ref.read(syncProvider.notifier).syncAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _index) return;
          setState(() => _index = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.movie_outlined),
            selectedIcon: Icon(Icons.movie_rounded),
            label: '番剧',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: '周表',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: '统计',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
