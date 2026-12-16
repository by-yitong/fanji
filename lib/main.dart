import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'data/db/app_database.dart';
import 'state/providers.dart';
import 'ui/onboarding/onboarding_page.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final database = await AppDatabase.open();

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(database),
      ],
      child: const BangumiLogApp(),
    ),
  );
}

class BangumiLogApp extends ConsumerWidget {
  const BangumiLogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    // 预览用：?onboarding=1 强制显示引导
    final forceOnboarding = Uri.base.queryParameters['onboarding'] == '1';

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        // 开了「跟随系统动态取色」且系统支持时，用系统配色
        final useDynamic = settings.useDynamicColor;
        return MaterialApp(
          title: '番迹',
          debugShowCheckedModeBanner: false,
          themeMode: settings.themeMode.mode,
          theme: AppTheme.light(
            settings.seedColor,
            dynamicScheme: useDynamic ? lightDynamic : null,
          ),
          darkTheme: AppTheme.dark(
            settings.seedColor,
            dynamicScheme: useDynamic ? darkDynamic : null,
          ),
          home: settings.onboardingDone && !forceOnboarding
              ? const AppShell()
              : const OnboardingPage(),
        );
      },
    );
  }
}
