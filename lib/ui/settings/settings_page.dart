import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../state/update_provider.dart';
import '../widgets/bits.dart';
import '../widgets/color_picker.dart';
import '../update/update_dialog.dart';

/// 我的页面：账号、同步、外观、数据
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final sync = ref.watch(syncProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            const SliverAppBar.large(title: Text('我的')),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
              sliver: SliverList.list(
                children: [
                  // 账号
                  _AccountCard(
                    onLogin: () => _showLoginDialog(context, ref),
                    onLogout: () => ref.read(syncProvider.notifier).logout(),
                  ),
                  const SizedBox(height: 24),

                  // 同步
                  _SectionTitle(title: '同步', subtitle: '与 Bangumi 收藏双向同步'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              settings.isLoggedIn
                                  ? Icons.cloud_done_rounded
                                  : Icons.cloud_off_rounded,
                              color: settings.isLoggedIn
                                  ? const Color(0xFF12B886)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                settings.lastSyncAt == null
                                    ? '尚未同步'
                                    : '上次同步：${_formatTime(settings.lastSyncAt!)}',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                        if (sync.isSyncing && sync.progress != null) ...[
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: sync.progress!.fraction,
                              minHeight: 6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${_stageLabel(sync.progress!.stage)} ${sync.progress!.current}/${sync.progress!.total}'
                            '${sync.progress!.detail == null ? '' : ' · ${sync.progress!.detail}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (sync.error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            sync.error!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        if (sync.lastResult != null && !sync.isSyncing) ...[
                          const SizedBox(height: 12),
                          Text(
                            sync.lastResult!.summary,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (sync.lastResult!.messages.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            for (final message
                                in sync.lastResult!.messages.take(5))
                              Text(
                                '· $message',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                          ],
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: sync.isSyncing || !settings.isLoggedIn
                                    ? null
                                    : () => ref
                                        .read(syncProvider.notifier)
                                        .syncAll(),
                                icon: sync.isSyncing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 18),
                                label: const Text('立即同步'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: sync.isSyncing || !settings.isLoggedIn
                                    ? null
                                    : () => ref
                                        .read(syncProvider.notifier)
                                        .pushOnly(),
                                child: const Text('仅上传'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: sync.isSyncing || !settings.isLoggedIn
                                    ? null
                                    : () => ref
                                        .read(syncProvider.notifier)
                                        .pullOnly(),
                                child: const Text('仅下载'),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 28),
                        SwitchListTile(
                          value: settings.autoSync,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('启动时自动同步'),
                          subtitle: const Text('打开 App 时与 Bangumi 同步一次'),
                          onChanged: (v) => ref
                              .read(settingsProvider.notifier)
                              .setAutoSync(v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 外观
                  _SectionTitle(title: '外观', subtitle: '主题与显示方式'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('主题模式', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 10),
                        AppSegmented<AppThemeMode>(
                          values: AppThemeMode.values,
                          labels: [
                            for (final mode in AppThemeMode.values) mode.label,
                          ],
                          selected: settings.themeMode,
                          onChanged: (mode) => ref
                              .read(settingsProvider.notifier)
                              .setThemeMode(mode),
                        ),
                        const SizedBox(height: 18),
                        Text('主题色', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 12),
                        AccentPicker(
                          selected: settings.accent,
                          custom: settings.customAccent,
                          onChanged: (accent) => ref
                              .read(settingsProvider.notifier)
                              .setAccent(accent),
                          onPickCustom: () async {
                            final picked = await showColorPickerDialog(
                              context,
                              initial: settings.seedColor,
                            );
                            if (picked != null) {
                              await ref
                                  .read(settingsProvider.notifier)
                                  .setCustomAccent(picked);
                            }
                          },
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '「自选」可任选颜色；颜色会按 Material 3 自动生成整套配色，浅色与深色模式都会适配。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Divider(height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '跟随系统动态取色',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '使用手机壁纸的配色（Material You），需系统支持',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: settings.useDynamicColor,
                              onChanged: (value) => ref
                                  .read(settingsProvider.notifier)
                                  .setUseDynamicColor(value),
                            ),
                          ],
                        ),
                        const Divider(height: 28),
                        Text('首页布局', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 10),
                        AppSegmented<HomeLayout>(
                          values: HomeLayout.values,
                          labels: [
                            for (final layout in HomeLayout.values)
                              layout.label,
                          ],
                          selected: settings.homeLayout,
                          onChanged: (layout) => ref
                              .read(settingsProvider.notifier)
                              .setHomeLayout(layout),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          settings.homeLayout.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 新手引导
                  _SectionTitle(title: '引导', subtitle: '重新选择布局与外观'),
                  AppCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.auto_fix_high_outlined),
                      title: const Text('重新查看新手引导'),
                      subtitle: const Text('会回到首次启动时的引导页'),
                      onTap: () => ref
                          .read(settingsProvider.notifier)
                          .resetOnboarding(),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 数据
                  _SectionTitle(title: '数据', subtitle: '所有记录都保存在本机'),
                  AppCard(
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.download_outlined),
                          title: const Text('导出备份'),
                          subtitle: const Text('把全部记录导出为 JSON 文本'),
                          onTap: () => _exportBackup(context, ref),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.upload_outlined),
                          title: const Text('导入备份'),
                          subtitle: const Text('粘贴备份 JSON 恢复记录'),
                          onTap: () => _importBackup(context, ref),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.delete_outline_rounded,
                            color: theme.colorScheme.error,
                          ),
                          title: Text(
                            '清空全部数据',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                          subtitle: const Text('删除本机所有记录与观看流水，需输入确认词'),
                          onTap: () => _confirmClear(context, ref),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 关于
                  _SectionTitle(title: '关于'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    theme.colorScheme.primary,
                                    theme.colorScheme.tertiary,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.movie_filter_rounded,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('番迹', style: theme.textTheme.titleMedium),
                                Text(
                                  'v${ref.watch(updateProvider).currentVersion?.shortText ?? '1.0.0'} · 本地优先的追番记录',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '封面、简介、评分等资料来自 Bangumi 番组计划，观看记录与进度保存在本机数据库中，可随时与 Bangumi 收藏同步。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.6,
                          ),
                        ),
                        const Divider(height: 24),
                        const UpdateEntryTile(),
                      ],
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

  static String _stageLabel(String stage) {
    switch (stage) {
      case 'uploading':
        return '上传中';
      case 'downloading':
        return '下载收藏';
      case 'merging':
        return '合并记录';
      case 'episodes':
        return '同步章节';
      default:
        return stage;
    }
  }

  static String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inDays < 1) return '${diff.inHours} 小时前';
    return '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')} '
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _showLoginDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    var loading = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('登录 Bangumi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '粘贴你的 Bangumi Access Token，App 只会用它同步收藏。',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Access Token',
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () => launchUrl(
                  Uri.parse('https://next.bgm.tv/demo/access-token'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text(
                  '如何获取 Access Token？',
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: loading
                  ? null
                  : () async {
                      final token = controller.text.trim();
                      if (token.isEmpty) return;
                      setState(() {
                        loading = true;
                        error = null;
                      });
                      final ok = await ref
                          .read(syncProvider.notifier)
                          .login(token);
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('登录成功')),
                        );
                      } else {
                        setState(() {
                          loading = false;
                          error = ref.read(syncProvider).error ?? '登录失败';
                        });
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('登录'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final json = await ref.read(libraryProvider.notifier).exportBackup();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导出备份'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              json,
              style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: json));
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('备份已复制到剪贴板')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('复制'),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入备份'),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: '在此粘贴备份 JSON',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              try {
                await ref.read(libraryProvider.notifier).importBackup(text);
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('导入成功')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('导入失败：$e')),
                  );
                }
              }
            },
            child: const Text('导入'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final records = ref.read(libraryProvider).value ?? const [];
    final logs = ref.read(logsProvider).value ?? const [];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ClearConfirmDialog(
        recordCount: records.length,
        logCount: logs.length,
      ),
    );
    if (confirmed == true) {
      await ref.read(libraryProvider.notifier).clearAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已清空本地数据')),
        );
      }
    }
  }
}

/// 清空数据确认弹窗：必须手动输入确认词才能继续
class ClearConfirmDialog extends StatefulWidget {
  const ClearConfirmDialog({
    super.key,
    required this.recordCount,
    required this.logCount,
  });

  final int recordCount;
  final int logCount;

  /// 用户必须完整输入这个词
  static const confirmWord = '清空';

  @override
  State<ClearConfirmDialog> createState() => ClearConfirmDialogState();
}

class ClearConfirmDialogState extends State<ClearConfirmDialog> {
  final _controller = TextEditingController();
  bool _matched = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    final matched = value.trim() == ClearConfirmDialog.confirmWord;
    if (matched != _matched) setState(() => _matched = matched);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;

    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: error, size: 32),
      title: const Text('清空全部数据'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '此操作会永久删除本机所有数据，且无法撤销：',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            _Bullet(text: '${widget.recordCount} 条番剧记录与章节进度'),
            _Bullet(text: '${widget.logCount} 条观看流水'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '已同步到 Bangumi 的收藏不会被删除，但本机记录无法恢复。建议先在「备份」里导出一份。',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(
                style: theme.textTheme.bodyMedium,
                children: [
                  const TextSpan(text: '请输入「'),
                  TextSpan(
                    text: ClearConfirmDialog.confirmWord,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: error,
                    ),
                  ),
                  const TextSpan(text: '」以确认：'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _onChanged,
              onSubmitted: (_) {
                if (_matched) Navigator.of(context).pop(true);
              },
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: ClearConfirmDialog.confirmWord,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: _matched
                    ? Icon(Icons.check_circle_rounded, color: error)
                    : null,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _matched ? () => Navigator.of(context).pop(true) : null,
          child: const Text('确认清空'),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: theme.colorScheme.error,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.onLogin, required this.onLogout});

  final VoidCallback onLogin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);

    if (!settings.isLoggedIn) {
      return AppCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('未登录 Bangumi', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        '登录后可把观看记录同步到 Bangumi 收藏',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onLogin,
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('使用 Access Token 登录'),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
            backgroundImage: settings.avatar == null
                ? null
                : NetworkImage(settings.avatar!),
            child: settings.avatar == null
                ? Icon(Icons.person_rounded, color: theme.colorScheme.primary)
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
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  '@${settings.username ?? ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onLogout,
            child: const Text('退出'),
          ),
        ],
      ),
    );
  }
}
