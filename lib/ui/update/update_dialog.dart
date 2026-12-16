import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../state/update_provider.dart';

/// 检查更新弹窗：显示新版本信息、Markdown 更新说明、下载进度与安装入口
class UpdateDialog extends ConsumerWidget {
  const UpdateDialog({super.key});

  /// 打开弹窗；返回时若已触发下载/安装则不再重复弹出
  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const UpdateDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(updateProvider);
    final release = state.release;
    final busy = state.phase == UpdatePhase.downloading ||
        state.phase == UpdatePhase.checking;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 头部
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.system_update_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '发现新版本',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _subtitle(state),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!busy)
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
            ),

            // 版本信息条
            if (release != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: _VersionStrip(state: state),
              ),

            const SizedBox(height: 12),

            // 更新说明（Markdown）
            Expanded(
              child: release == null
                  ? const SizedBox.shrink()
                  : Container(
                      margin: const EdgeInsets.symmetric(horizontal: 22),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: release.body.trim().isEmpty
                          ? Center(
                              child: Text(
                                '这个版本没有填写更新说明',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            )
                          : SingleChildScrollView(
                              child: MarkdownBody(
                                data: release.body,
                                styleSheet: _styleSheet(theme),
                                onTapLink: (text, href, title) {
                                  if (href == null) return;
                                  launchUrl(
                                    Uri.parse(href),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                              ),
                            ),
                    ),
            ),

            // 下载进度
            if (state.phase == UpdatePhase.downloading ||
                state.phase == UpdatePhase.ready)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                child: _ProgressBlock(state: state),
              ),

            // 错误提示
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 操作按钮
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: _Actions(state: state),
            ),
          ],
        ),
      ),
    );
  }

  static String _subtitle(UpdateState state) {
    final release = state.release;
    if (release == null) return '';
    final date = release.dateText;
    return date.isEmpty ? release.tagName : '${release.tagName} · $date';
  }

  /// 手动构造样式表：markdown 包依赖 Flutter 原生 ThemeData，
  /// 与本项目使用的 `material_ui` ThemeData 类型不兼容。
  static MarkdownStyleSheet _styleSheet(ThemeData theme) {
    final body = theme.textTheme.bodyMedium!.copyWith(
      height: 1.65,
      color: theme.colorScheme.onSurface,
    );
    return MarkdownStyleSheet(
      p: body,
      a: body.copyWith(
        color: theme.colorScheme.primary,
        decoration: TextDecoration.underline,
      ),
      h1: theme.textTheme.titleLarge!.copyWith(
        fontWeight: FontWeight.w800,
        color: theme.colorScheme.onSurface,
      ),
      h2: theme.textTheme.titleMedium!.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurface,
      ),
      h3: theme.textTheme.titleSmall!.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurface,
      ),
      h4: theme.textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700),
      h5: theme.textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
      h6: theme.textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w700),
      em: body.copyWith(fontStyle: FontStyle.italic),
      strong: body.copyWith(fontWeight: FontWeight.w700),
      del: body.copyWith(decoration: TextDecoration.lineThrough),
      listBullet: body,
      blockquote: body.copyWith(color: theme.colorScheme.onSurfaceVariant),
      code: theme.textTheme.bodySmall!.copyWith(
        fontFamily: 'monospace',
        color: theme.colorScheme.onSurface,
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
      ),
      blockSpacing: 10,
      listIndent: 22,
      blockquotePadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      blockquoteDecoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 3),
        ),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      codeblockDecoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant,
            width: 1,
          ),
        ),
      ),
    );
  }
}

/// 版本对比条：当前版本 → 新版本
class _VersionStrip extends StatelessWidget {
  const _VersionStrip({required this.state});

  final UpdateState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = state.currentVersion?.shortText ?? '--';
    final latest = state.release?.version?.shortText ??
        state.release?.tagName ??
        '--';

    Widget chip(String label, String value, {bool highlight = false}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: highlight
              ? theme.colorScheme.primary.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: highlight ? theme.colorScheme.primary : null,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: chip('当前版本', current)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Expanded(child: chip('新版本', latest, highlight: true)),
      ],
    );
  }
}

/// 下载进度块
class _ProgressBlock extends StatelessWidget {
  const _ProgressBlock({required this.state});

  final UpdateState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = state.phase == UpdatePhase.ready;
    final progress = state.progress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              ready ? Icons.check_circle_rounded : Icons.downloading_rounded,
              size: 16,
              color: ready
                  ? const Color(0xFF12B886)
                  : theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              ready ? '下载完成' : '正在下载',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            if (!ready && state.speedText.isNotEmpty) ...[
              Text(
                state.speedText,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              ready ? state.sizeText.split(' / ').first : state.progressText,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ready ? 1 : progress,
            minHeight: 7,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          ready
              ? '点击「立即安装」后系统会弹出安装确认'
              : progress == null
                  ? '已下载 ${state.sizeText}'
                  : state.sizeText,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// 底部按钮区
class _Actions extends ConsumerWidget {
  const _Actions({required this.state});

  final UpdateState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(updateProvider.notifier);
    final release = state.release;

    switch (state.phase) {
      case UpdatePhase.checking:
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Text(
              '正在检查…',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        );

      case UpdatePhase.downloading:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: controller.cancelDownload,
                child: const Text('取消下载'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: null,
                child: Text('下载中 ${state.progressText}'),
              ),
            ),
          ],
        );

      case UpdatePhase.ready:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('稍后安装'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: controller.install,
                icon: const Icon(Icons.install_mobile_rounded, size: 18),
                label: const Text('立即安装'),
              ),
            ),
          ],
        );

      case UpdatePhase.error:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: state.release == null
                    ? controller.check
                    : controller.download,
                child: Text(state.release == null ? '重试' : '重新下载'),
              ),
            ),
          ],
        );

      case UpdatePhase.upToDate:
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        );

      case UpdatePhase.available:
      case UpdatePhase.idle:
        final hasAsset = state.asset != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.asset != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '安装包：${state.asset!.name}'
                  '${state.asset!.sizeText.isEmpty ? '' : '（${state.asset!.sizeText}）'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      controller.ignoreCurrent();
                      Navigator.of(context).pop();
                    },
                    child: const Text('忽略此版本'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: hasAsset
                      ? FilledButton.icon(
                          onPressed: controller.download,
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('下载更新'),
                        )
                      : FilledButton(
                          onPressed: () {
                            final url = release?.htmlUrl;
                            if (url != null && url.isNotEmpty) {
                              launchUrl(
                                Uri.parse(url),
                                mode: LaunchMode.externalApplication,
                              );
                            }
                            Navigator.of(context).pop();
                          },
                          child: const Text('去 GitHub 下载'),
                        ),
                ),
              ],
            ),
          ],
        );
    }
  }
}

/// 「关于」区块里的更新入口卡片
class UpdateEntryTile extends ConsumerWidget {
  const UpdateEntryTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(updateProvider);

    String subtitle;
    IconData icon;
    Color? iconColor;

    switch (state.phase) {
      case UpdatePhase.checking:
        subtitle = '正在检查…';
        icon = Icons.sync_rounded;
        break;
      case UpdatePhase.available:
        subtitle = '发现新版本 ${state.release?.tagName ?? ''}';
        icon = Icons.system_update_rounded;
        iconColor = theme.colorScheme.primary;
        break;
      case UpdatePhase.downloading:
        subtitle = '下载中 ${state.progressText}';
        icon = Icons.downloading_rounded;
        iconColor = theme.colorScheme.primary;
        break;
      case UpdatePhase.ready:
        subtitle = '已下载完成，点击安装';
        icon = Icons.install_mobile_rounded;
        iconColor = theme.colorScheme.primary;
        break;
      case UpdatePhase.error:
        subtitle = state.error ?? '检查失败';
        icon = Icons.error_outline_rounded;
        iconColor = theme.colorScheme.error;
        break;
      case UpdatePhase.upToDate:
        subtitle = '已是最新版本';
        icon = Icons.check_circle_outline_rounded;
        break;
      case UpdatePhase.idle:
        subtitle = '从 GitHub 获取最新版本';
        icon = Icons.system_update_alt_rounded;
        break;
    }

    final showDot = state.hasUpdate;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, color: iconColor),
          if (showDot)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: const Color(0xFFFA5252),
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.colorScheme.surface, width: 1.5),
                ),
              ),
            ),
        ],
      ),
      title: const Text('检查更新'),
      subtitle: Text(subtitle),
      trailing: state.phase == UpdatePhase.checking
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : const Icon(Icons.chevron_right_rounded),
      onTap: () async {
        final controller = ref.read(updateProvider.notifier);
        if (state.phase == UpdatePhase.ready) {
          await controller.install();
          return;
        }
        if (state.phase != UpdatePhase.available) {
          await controller.check();
        }
        if (!context.mounted) return;
        final next = ref.read(updateProvider);
        if (next.phase == UpdatePhase.available ||
            next.phase == UpdatePhase.error) {
          await UpdateDialog.show(context);
        } else if (next.phase == UpdatePhase.upToDate) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '当前已是最新版本（v${next.currentVersion?.shortText ?? '--'}）',
              ),
            ),
          );
        }
      },
    );
  }
}
