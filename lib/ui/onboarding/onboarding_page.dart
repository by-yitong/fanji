import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';
import '../widgets/bits.dart';
import '../widgets/layout_stage.dart';

/// 首次启动引导：欢迎 → 首页布局 → 外观 → Bangumi 账号 → 完成
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  late final PageController _controller;
  late int _step;
  final _tokenController = TextEditingController();
  bool _loggingIn = false;
  String? _loginError;

  static const _stepCount = 5;

  @override
  void initState() {
    super.initState();
    final raw = int.tryParse(Uri.base.queryParameters['step'] ?? '');
    _step = (raw == null || raw < 0 || raw >= _stepCount) ? 0 : raw;
    _controller = PageController(initialPage: _step);
  }

  @override
  void dispose() {
    _controller.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _goTo(int step) {
    setState(() => _step = step);
    _controller.animateToPage(
      step,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).completeOnboarding();
  }

  Future<void> _login() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _loginError = '请先粘贴 Access Token');
      return;
    }
    setState(() {
      _loggingIn = true;
      _loginError = null;
    });
    final ok = await ref.read(syncProvider.notifier).login(token);
    if (!mounted) return;
    setState(() {
      _loggingIn = false;
      if (ok) {
        _tokenController.clear();
      } else {
        _loginError = ref.read(syncProvider).error ?? '登录失败，请检查 Token';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _step == _stepCount - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // 顶部：跳过
            SizedBox(
              height: 52,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  if (_step > 0)
                    IconButton(
                      tooltip: '上一步',
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => _goTo(_step - 1),
                    ),
                  const Spacer(),
                  if (!isLast)
                    TextButton(
                      onPressed: _finish,
                      child: const Text('跳过'),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
            ),

            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (index) => setState(() => _step = index),
                children: [
                  const _WelcomeStep(),
                  const _LayoutStep(),
                  const _AppearanceStep(),
                  _AccountStep(
                    controller: _tokenController,
                    loggingIn: _loggingIn,
                    error: _loginError,
                    onLogin: _login,
                  ),
                  const _DoneStep(),
                ],
              ),
            ),

            // 底部：指示点 + 按钮
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _stepCount; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _step ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _step
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface
                                    .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: isLast ? _finish : () => _goTo(_step + 1),
                      child: Text(isLast ? '开始使用' : '下一步'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepShell extends StatelessWidget {
  const _StepShell({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.tertiary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.movie_filter_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          const SizedBox(height: 22),
          Text(
            '欢迎来到番迹',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '记录你追的每一部番剧。\n接下来花一分钟，选好喜欢的布局和主题。',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 26),
          const _FeatureTile(
            icon: Icons.image_outlined,
            title: '封面与资料来自 Bangumi',
            message: '搜索番剧即可自动补全封面、简介、评分与章节。',
          ),
          const SizedBox(height: 12),
          const _FeatureTile(
            icon: Icons.phone_iphone_rounded,
            title: '记录保存在本机',
            message: '离线也能记录进度，数据不会经过任何第三方服务器。',
          ),
          const SizedBox(height: 12),
          const _FeatureTile(
            icon: Icons.sync_rounded,
            title: '可同步到 Bangumi 收藏',
            message: '填入 Access Token 后，观看进度与收藏双向同步。',
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutStep extends ConsumerWidget {
  const _LayoutStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '挑一个首页布局',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '左右拖动底部胶囊切换，中间就是首页的实际效果。之后随时可以在首页右上角或「我的」里更换。',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LayoutStagePicker(
              selected: settings.homeLayout,
              onChanged: (layout) =>
                  ref.read(settingsProvider.notifier).setHomeLayout(layout),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceStep extends ConsumerWidget {
  const _AppearanceStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return _StepShell(
      title: '选一个外观',
      subtitle: '主题色会应用到按钮、进度条与导航栏。选择后立即生效。',
      children: [
        Text('主题模式', style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        AppSegmented<AppThemeMode>(
          values: AppThemeMode.values,
          labels: [for (final mode in AppThemeMode.values) mode.label],
          selected: settings.themeMode,
          onChanged: notifier.setThemeMode,
        ),
        const SizedBox(height: 8),
        Text(
          '「跟随系统」会随手机的深色模式自动切换。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 26),
        Text('主题色', style: theme.textTheme.titleSmall),
        const SizedBox(height: 12),
        AccentPicker(
          selected: settings.accent,
          onChanged: notifier.setAccent,
        ),
      ],
    );
  }
}

class _AccountStep extends ConsumerWidget {
  const _AccountStep({
    required this.controller,
    required this.loggingIn,
    required this.error,
    required this.onLogin,
  });

  final TextEditingController controller;
  final bool loggingIn;
  final String? error;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);

    return _StepShell(
      title: '连接 Bangumi（可选）',
      subtitle: '填入 Access Token 后即可同步收藏与观看进度。\n不填也能正常使用，记录一样保存在本机。',
      children: [
        if (settings.isLoggedIn)
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor:
                      theme.colorScheme.primary.withValues(alpha: 0.14),
                  backgroundImage: settings.avatar == null
                      ? null
                      : NetworkImage(settings.avatar!),
                  child: settings.avatar == null
                      ? Icon(
                          Icons.person_rounded,
                          color: theme.colorScheme.primary,
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.nickname?.isNotEmpty == true
                            ? settings.nickname!
                            : settings.username ?? 'Bangumi 用户',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '已连接，可以同步收藏',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(syncProvider.notifier).logout(),
                  child: const Text('退出'),
                ),
              ],
            ),
          )
        else ...[
          TextField(
            controller: controller,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              hintText: '粘贴 Access Token',
              prefixIcon: Icon(Icons.key_rounded),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: loggingIn ? null : onLogin,
              icon: loggingIn
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.login_rounded, size: 18),
              label: const Text('验证并登录'),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '如何获取 Access Token？',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  '在 Bangumi 官网的个人设置页生成并复制一串 Token，粘贴到上方即可。Token 只保存在这台手机上。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => launchUrl(
                    Uri.parse('https://next.bgm.tv/demo/access-token'),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '打开 Bangumi 获取页面',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                value: settings.autoSync,
                contentPadding: EdgeInsets.zero,
                title: const Text('启动时自动同步'),
                subtitle: const Text('每次打开 App 时与 Bangumi 同步一次'),
                onChanged: (v) =>
                    ref.read(settingsProvider.notifier).setAutoSync(v),
              ),
              const SizedBox(height: 4),
              Text(
                settings.isLoggedIn
                    ? '默认关闭。关闭时数据只在本机保存，需要时到「我的」页面手动同步。'
                    : '默认关闭。登录 Bangumi 后该选项才会生效。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '现在不登录也没关系，之后可以在「我的」页面随时登录。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DoneStep extends ConsumerWidget {
  const _DoneStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);

    return _StepShell(
      title: '一切就绪',
      subtitle: '下面是当前的选择，开始后随时可以再改。',
      children: [
        AppCard(
          child: Column(
            children: [
              _SummaryRow(
                icon: Icons.grid_view_rounded,
                label: '首页布局',
                value: '${settings.homeLayout.label} · ${settings.homeLayout.description}',
              ),
              const Divider(height: 22),
              _SummaryRow(
                icon: Icons.palette_outlined,
                label: '外观',
                value: '${settings.themeMode.label} · ${settings.accent.label}',
              ),
              const Divider(height: 22),
              _SummaryRow(
                icon: Icons.account_circle_outlined,
                label: 'Bangumi 账号',
                value: settings.isLoggedIn
                    ? (settings.nickname?.isNotEmpty == true
                        ? settings.nickname!
                        : settings.username ?? '已登录')
                    : '暂不登录（本地使用）',
              ),
              const Divider(height: 22),
              _SummaryRow(
                icon: Icons.sync_rounded,
                label: '启动时自动同步',
                value: settings.autoSync ? '已开启' : '已关闭',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '首页右上角的「+」可以搜索并添加番剧；「周表」可以看每天有哪些番剧更新。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
