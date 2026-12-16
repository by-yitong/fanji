import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../data/models/bangumi_models.dart';
import '../../data/models/local_models.dart';
import '../../state/providers.dart';
import '../detail/detail_page.dart';
import '../discover/discover_page.dart';
import '../library/library_page.dart' show RecordListTile;
import '../widgets/bits.dart';
import '../widgets/poster.dart';

const _weekdayLabels = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

/// 周表页：每天有哪些番剧更新
class SchedulePage extends ConsumerStatefulWidget {
  const SchedulePage({super.key});

  @override
  ConsumerState<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends ConsumerState<SchedulePage> {
  late int _weekday = DateTime.now().weekday;

  /// 默认只看自己番剧里的更新；打开后显示 Bangumi 全站当季放送
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final async = ref.watch(calendarProvider);
    final records = ref.watch(libraryProvider).value ?? const [];
    final inLibrary = {for (final r in records) r.subjectId: r};

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const _ScheduleSkeleton(),
          error: (e, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: '周表加载失败',
            message: '$e',
            action: FilledButton.tonal(
              onPressed: () => ref.invalidate(calendarProvider),
              child: const Text('重试'),
            ),
          ),
          data: (days) {
            // Bangumi 周表里「条目 id → 星期」，用于给在播番剧定星期
            final calendarWeekday = <int, int>{};
            for (final d in days) {
              for (final s in d.items) {
                calendarWeekday[s.id] = d.weekdayId;
              }
            }
            final byWeekday = {for (final d in days) d.weekdayId: d};

            // 用户自己的番剧按星期分组：在播的用周表数据，其余按首播日期推算
            final mineByWeekday = <int, List<WatchRecord>>{
              for (var i = 1; i <= 7; i++) i: <WatchRecord>[],
            };
            final undated = <WatchRecord>[];
            for (final record in records) {
              final weekday =
                  calendarWeekday[record.subjectId] ??
                  _weekdayOfAirDate(record.airDate);
              if (weekday == null) {
                undated.add(record);
              } else {
                mineByWeekday[weekday]!.add(record);
              }
            }

            final mine = mineByWeekday[_weekday] ?? const <WatchRecord>[];
            final all = byWeekday[_weekday]?.items ?? const <BgmSubject>[];

            int countFor(int weekday) => _showAll
                ? (byWeekday[weekday]?.items.length ?? 0)
                : (mineByWeekday[weekday]?.length ?? 0);

            return CustomScrollView(
              slivers: [
                SliverAppBar.large(
                  title: const Text('周表'),
                  actions: [
                    IconButton(
                      tooltip: '刷新',
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: () => ref.invalidate(calendarProvider),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 46,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.pagePadding,
                      ),
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (var i = 0; i < _weekdayLabels.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: AppFilterPill(
                              label: _weekdayLabels[i],
                              count: countFor(i + 1),
                              selected: _weekday == i + 1,
                              onTap: () => setState(() => _weekday = i + 1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                    child: Row(
                      children: [
                        Text(
                          _showAll
                              ? '${_weekdayLabels[_weekday - 1]} · 全站 ${all.length} 部'
                              : '${_weekdayLabels[_weekday - 1]} · 我的 ${mine.length} 部',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_weekday == DateTime.now().weekday)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '今天',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const Spacer(),
                        AppFilterPill(
                          label: '全站放送',
                          icon: Icons.public_rounded,
                          selected: _showAll,
                          onTap: () => setState(() => _showAll = !_showAll),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showAll)
                  if (all.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.event_busy_rounded,
                        title: '这天没有放送',
                        message: '换一天看看',
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                      sliver: SliverList.separated(
                        itemCount: all.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final subject = all[index];
                          return SubjectResultTile(
                            subject: subject,
                            record: inLibrary[subject.id],
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DetailPage(
                                  subjectId: subject.id,
                                  preview: subject,
                                ),
                              ),
                            ),
                            onQuickAdd: () => _quickAdd(subject),
                          )
                              .animate(delay: (30 * (index % 10)).ms)
                              .fadeIn(duration: 260.ms)
                              .slideY(begin: 0.06, end: 0);
                        },
                      ),
                    )
                else if (mine.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.event_available_rounded,
                      title: records.isEmpty
                          ? '还没有番剧'
                          : '这天没有你追的番更新',
                      message: records.isEmpty
                          ? '先在番剧页点「+」添加想追的番剧，\n这里就会显示每天的更新安排。'
                          : '你追的番这天没有更新。\n可以打开右上角「全站放送」看看当天有什么新番。',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                    sliver: SliverList.separated(
                      itemCount: mine.length + (undated.isEmpty ? 0 : 1),
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        if (index >= mine.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '另有 ${undated.length} 部番剧无法确定更新日（缺少播出日期）',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        }
                        final record = mine[index];
                        return RecordListTile(
                          record: record,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  DetailPage(subjectId: record.subjectId),
                            ),
                          ),
                          onWatchNext: () => ref
                              .read(libraryProvider.notifier)
                              .watchNext(record.subjectId),
                        )
                            .animate(delay: (30 * (index % 10)).ms)
                            .fadeIn(duration: 260.ms)
                            .slideY(begin: 0.06, end: 0);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _quickAdd(BgmSubject subject) async {
    await ref
        .read(libraryProvider.notifier)
        .addSubject(subject, status: WatchStatus.doing);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('「${subject.displayName}」已加入番剧')),
    );
  }

  /// 由首播日期推算星期（1=周一 … 7=周日）
  static int? _weekdayOfAirDate(String? airDate) {
    if (airDate == null || airDate.trim().isEmpty) return null;
    final date = DateTime.tryParse(airDate.trim());
    if (date == null) return null;
    return date.weekday;
  }
}

class _ScheduleSkeleton extends StatelessWidget {
  const _ScheduleSkeleton();

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverAppBar.large(title: Text('周表')),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 46,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < 7; i++)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SkeletonBox(width: 64, height: 36, radius: 13),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
          sliver: SliverList.separated(
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 74, height: 104, radius: 12),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 14, radius: 7),
                      SizedBox(height: 10),
                      SkeletonBox(height: 11, width: 120, radius: 6),
                      SizedBox(height: 10),
                      SkeletonBox(height: 11, width: 80, radius: 6),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
