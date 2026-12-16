import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../state/providers.dart';
import '../widgets/bits.dart';

/// 统计页
class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stats = ref.watch(statsProvider);
    final hours = (stats.totalMinutes / 60).toStringAsFixed(1);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            const SliverAppBar.large(title: Text('统计')),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
              sliver: SliverList.list(
                children: [
                  // 概览
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: '番剧条目',
                          value: '${stats.totalRecords}',
                          unit: '部',
                          icon: Icons.video_library_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatTile(
                          label: '已看集数',
                          value: '${stats.totalWatchedEpisodes}',
                          unit: '集',
                          icon: Icons.play_circle_fill_rounded,
                          accent: const Color(0xFF12B886),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: '观看时长（估算）',
                          value: hours,
                          unit: '小时',
                          icon: Icons.schedule_rounded,
                          accent: const Color(0xFFF59F00),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatTile(
                          label: '连续观看',
                          value: '${stats.streak}',
                          unit: '天',
                          icon: Icons.local_fire_department_rounded,
                          accent: const Color(0xFFFA5252),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: '本周观看',
                          value: '${stats.thisWeekEpisodes}',
                          unit: '集',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatTile(
                          label: '本月观看',
                          value: '${stats.thisMonthEpisodes}',
                          unit: '集',
                        ),
                      ),
                    ],
                  ),

                  // 热力图
                  const SectionHeader(
                    title: '最近 4 周',
                    subtitle: '每格代表一天，颜色越深观看越多',
                    padding: EdgeInsets.fromLTRB(0, 28, 0, 12),
                  ),
                  AppCard(
                    child: _Heatmap(daily: stats.dailyCount),
                  ),

                  // 状态分布
                  const SectionHeader(
                    title: '收藏状态',
                    padding: EdgeInsets.fromLTRB(0, 28, 0, 12),
                  ),
                  AppCard(
                    child: _StatusDistribution(counts: stats.statusCount),
                  ),

                  // 评分分布
                  const SectionHeader(
                    title: '我的评分',
                    padding: EdgeInsets.fromLTRB(0, 28, 0, 12),
                  ),
                  AppCard(
                    child: _RateDistribution(distribution: stats.rateDistribution),
                  ),

                  const SizedBox(height: 8),
                  Text(
                    '时长按每集 24 分钟估算，仅供参考。',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.daily});

  final Map<DateTime, int> daily;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = daily.keys.toList()..sort();
    final maxCount = daily.values.fold<int>(1, (a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: days.map((day) {
            final count = daily[day] ?? 0;
            final intensity = count == 0 ? 0.0 : 0.25 + 0.75 * (count / maxCount);
            return Tooltip(
              message: '${DateFormat('MM/dd').format(day)} · $count 集',
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: count == 0
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.06)
                      : theme.colorScheme.primary.withValues(alpha: intensity),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              '少',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 6),
            for (final alpha in [0.06, 0.3, 0.55, 0.8, 1.0])
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: alpha <= 0.06
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.06)
                        : theme.colorScheme.primary.withValues(alpha: alpha),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            const SizedBox(width: 2),
            Text(
              '多',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusDistribution extends StatelessWidget {
  const _StatusDistribution({required this.counts});

  final Map<WatchStatus, int> counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      return Text(
        '还没有收藏记录',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Column(
      children: [
        for (final status in kStatusOrder)
          if ((counts[status] ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      status.label,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: (counts[status] ?? 0) / total,
                        ),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 10,
                          backgroundColor: theme.colorScheme.onSurface
                              .withValues(alpha: 0.06),
                          valueColor: AlwaysStoppedAnimation(
                            StatusBadge.colorOf(status, theme.colorScheme),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${counts[status]}',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _RateDistribution extends StatelessWidget {
  const _RateDistribution({required this.distribution});

  final Map<int, int> distribution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (distribution.isEmpty) {
      return Text(
        '还没有评分，在条目详情里可以打分',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    final maxCount = distribution.values.fold<int>(1, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 130,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var score = 1; score <= 10; score++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    distribution[score] == null ? '' : '${distribution[score]}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(
                      begin: 0,
                      end: (distribution[score] ?? 0) / maxCount,
                    ),
                    duration: Duration(milliseconds: 500 + score * 40),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => Container(
                      height: 76 * value + 2,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: value == 0
                            ? theme.colorScheme.onSurface
                                .withValues(alpha: 0.06)
                            : theme.colorScheme.primary
                                .withValues(alpha: 0.35 + 0.65 * value),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('$score', style: theme.textTheme.labelSmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
