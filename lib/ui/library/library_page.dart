import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/layout.dart';
import '../../core/theme.dart';
import '../../data/models/local_models.dart';
import '../../state/providers.dart';
import '../detail/detail_page.dart';
import '../discover/discover_page.dart';
import 'local_search_page.dart';
import '../widgets/bits.dart';
import '../widgets/layout_stage.dart';
import '../widgets/poster.dart';

enum LibrarySort {
  recent('最近观看'),
  added('最近添加'),
  score('评分最高'),
  name('名称');

  const LibrarySort(this.label);
  final String label;
}

/// 番剧页
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  WatchStatus? _filter;
  LibrarySort _sort = LibrarySort.recent;

  /// 卡片高宽比：整张封面铺满，文字叠在图上
  static const double _cardAspect = 0.56;

  /// 宽屏下自动增加列数
  int _columnsFor(BuildContext context, HomeLayout layout) {
    final width = MediaQuery.sizeOf(context).width;
    if (layout.isList) return width >= 1000 ? 2 : 1;
    final base = layout.columns;
    if (width >= 1200) return base + 3;
    if (width >= 900) return base + 2;
    if (width >= 640) return base + 1;
    return base;
  }

  List<WatchRecord> _apply(List<WatchRecord> records) {
    var list = records;
    if (_filter != null) {
      list = list.where((r) => r.status == _filter).toList();
    }
    switch (_sort) {
      case LibrarySort.recent:
        list.sort((a, b) {
          final at = a.lastWatchedAt ?? a.addedAt;
          final bt = b.lastWatchedAt ?? b.addedAt;
          return bt.compareTo(at);
        });
      case LibrarySort.added:
        list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      case LibrarySort.score:
        list.sort((a, b) => b.score.compareTo(a.score));
      case LibrarySort.name:
        list.sort((a, b) => a.displayName.compareTo(b.displayName));
    }
    return list;
  }

  void _openSearch(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SearchPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(libraryProvider);
    final settings = ref.watch(settingsProvider);
    final layout = settings.homeLayout;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const _LibrarySkeleton(),
          error: (e, _) => EmptyState(
            icon: Icons.error_outline_rounded,
            title: '番剧加载失败',
            message: '$e',
            action: FilledButton.tonal(
              onPressed: () => ref.read(libraryProvider.notifier).refresh(),
              child: const Text('重试'),
            ),
          ),
          data: (records) {
            final visible = _apply(records);
            final columns = _columnsFor(context, layout);
            return CustomScrollView(
              slivers: [
                SliverAppBar.large(
                  title: const Text('番剧'),
                  actions: [
                    IconButton(
                      tooltip: '搜索',
                      icon: const Icon(Icons.search_rounded),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const LocalSearchPage(),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '排序',
                      icon: const Icon(Icons.swap_vert_rounded),
                      onPressed: () => _showSortSheet(context),
                    ),
                    IconButton(
                      tooltip: '布局',
                      icon: Icon(
                        layout.isList
                            ? Icons.view_agenda_outlined
                            : Icons.grid_view_rounded,
                      ),
                      onPressed: () => _showLayoutSheet(context, layout),
                    ),
                    IconButton(
                      tooltip: '添加番剧',
                      icon: const Icon(Icons.add_rounded),
                      onPressed: () => _openSearch(context),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
                SliverToBoxAdapter(
                  child: _StatusFilterBar(
                    records: records,
                    selected: _filter,
                    onSelected: (s) => setState(() => _filter = s),
                  ),
                ),
                if (visible.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmpty(context, records.isEmpty),
                  )
                else if (layout.isList)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.pagePadding,
                      8,
                      AppTheme.pagePadding,
                      110,
                    ),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 136,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final record = visible[index];
                          return RecordListTile(
                            record: record,
                            onTap: () => _openDetail(context, record),
                            onWatchNext: () => _watchNext(context, record),
                          )
                              .animate(delay: (40 * (index % 12)).ms)
                              .fadeIn(duration: 320.ms)
                              .slideY(begin: 0.08, end: 0);
                        },
                        childCount: visible.length,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.pagePadding,
                      8,
                      AppTheme.pagePadding,
                      110,
                    ),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 14,
                        childAspectRatio: _cardAspect,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final record = visible[index];
                          return RecordCard(
                            record: record,
                            onTap: () => _openDetail(context, record),
                            onWatchNext: () => _watchNext(context, record),
                          )
                              .animate(delay: (40 * (index % 12)).ms)
                              .fadeIn(duration: 320.ms)
                              .slideY(begin: 0.08, end: 0);
                        },
                        childCount: visible.length,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, bool libraryEmpty) {
    if (libraryEmpty) {
      return EmptyState(
        icon: Icons.movie_outlined,
        title: '还没有番剧',
        message: '搜索 Bangumi 条目并加入，\n就能在这里记录观看进度。',
        action: FilledButton.icon(
          onPressed: () => _openSearch(context),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('添加番剧'),
        ),
      );
    }
    return EmptyState(
      icon: Icons.filter_list_off_rounded,
      title: '没有符合条件的番剧',
      message: '切换筛选条件试试',
      action: TextButton(
        onPressed: () => setState(() => _filter = null),
        child: const Text('清除筛选'),
      ),
    );
  }

  void _openDetail(BuildContext context, WatchRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(subjectId: record.subjectId),
      ),
    );
  }

  Future<void> _watchNext(BuildContext context, WatchRecord record) async {
    final before = record.watchedEpisodes;
    final updated = await ref
        .read(libraryProvider.notifier)
        .watchNext(record.subjectId);
    if (!context.mounted || updated == null) return;
    if (updated.watchedEpisodes == before) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('「${record.displayName}」已全部看完')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '「${record.displayName}」已看到第 ${updated.watchedEpisodes} 集',
        ),
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  void _showSortSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 4),
            Text('排序方式', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final sort in LibrarySort.values)
              ListTile(
                title: Text(sort.label),
                trailing: _sort == sort
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  setState(() => _sort = sort);
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showLayoutSheet(BuildContext context, HomeLayout current) {
    final records = ref.read(libraryProvider).value ?? const <WatchRecord>[];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.78,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('首页布局', style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  records.isEmpty
                      ? '选一个喜欢的排列方式（当前没有番剧，先用示例预览）'
                      : '选一个喜欢的排列方式，下面是你自己的番剧',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Consumer(
                    builder: (context, ref, _) {
                      final selected = ref.watch(
                        settingsProvider.select((s) => s.homeLayout),
                      );
                      return LayoutStagePicker(
                        selected: selected,
                        records: records.isEmpty ? null : records,
                        onChanged: (layout) => ref
                            .read(settingsProvider.notifier)
                            .setHomeLayout(layout),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 状态筛选条
class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({
    required this.records,
    required this.selected,
    required this.onSelected,
  });

  final List<WatchRecord> records;
  final WatchStatus? selected;
  final ValueChanged<WatchStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final counts = <WatchStatus, int>{};
    for (final r in records) {
      counts[r.status] = (counts[r.status] ?? 0) + 1;
    }

    return SizedBox(
      height: 46,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.pagePadding),
        scrollDirection: Axis.horizontal,
        children: [
          _FilterChip(
            label: '全部',
            count: records.length,
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final status in kStatusOrder)
            _FilterChip(
              label: status.label,
              count: counts[status] ?? 0,
              selected: selected == status,
              color: StatusBadge.colorOf(status, Theme.of(context).colorScheme),
              onTap: () => onSelected(selected == status ? null : status),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected
              ? accent
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: selected
                          ? Colors.white
                          : theme.colorScheme.onSurface,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.85)
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 番剧卡片（网格布局）：整张封面铺满，文字与进度叠在图上
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.record,
    required this.onTap,
    required this.onWatchNext,
  });

  final WatchRecord record;
  final VoidCallback onTap;
  final VoidCallback onWatchNext;

  static bool _watchedToday(WatchRecord r) {
    final last = r.lastWatchedAt;
    if (last == null) return false;
    final now = DateTime.now();
    return last.year == now.year &&
        last.month == now.month &&
        last.day == now.day;
  }

  static String _todayText(WatchRecord r) {
    if (r.watchedEpisodes == 0) return '还没开始看';
    if (_watchedToday(r)) return '今天已记录';
    if (r.isCompleted) return '已看完';
    return '今天还没记';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final scale = (w / 170).clamp(0.62, 1.35);
          final showToday = h >= 150 && w >= 100;
          final showPlatform =
              h >= 168 && w >= 110 && (record.platform?.isNotEmpty ?? false);
          // 宽度不够时依次舍弃：状态胶囊 → 右上角类型文字
          final showStatus = w >= 116;
          final showKindText = w >= 84;
          final pad = (w * 0.06).clamp(7.0, 12.0);
          final plusSize = w >= 110 ? 46.0 : (w >= 84 ? 38.0 : 32.0);

          return ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: 'poster-${record.subjectId}',
                  child: Poster(
                    url: record.coverUrl,
                    title: record.displayName,
                    seed: record.subjectId,
                    radius: 0,
                    showTitle: false,
                  ),
                ),
                // 上下压暗，保证叠字可读
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x73000000),
                        Color(0x00000000),
                        Color(0x00000000),
                        Color(0xD9000000),
                      ],
                      stops: [0, 0.22, 0.46, 1],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, pad, pad, pad + 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 顶部：类型图标 + 收藏状态 + 条目类型
                      Row(
                        children: [
                          _KindBadge(kind: record.kind),
                          if (showStatus) ...[
                            const SizedBox(width: 6),
                            _StatusPill(status: record.status),
                          ],
                          const SizedBox(width: 6),
                          Expanded(
                            child: showKindText
                                ? Text(
                                    record.kind == SubjectKind.anime
                                        ? '动漫'
                                        : record.kind.label,
                                    textAlign: TextAlign.right,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13 * scale,
                                      fontWeight: FontWeight.w700,
                                      shadows: _textShadows,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // 标题
                      Text(
                        record.displayName,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19 * scale,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          shadows: _textShadows,
                        ),
                      ),
                      SizedBox(height: 10 * scale),
                      // 进度 + 加一集按钮
                      if (w >= 110)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          '${record.watchedEpisodes}',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 40 * scale,
                                            fontWeight: FontWeight.w800,
                                            height: 1,
                                            shadows: _textShadows,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '集',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16 * scale,
                                            fontWeight: FontWeight.w700,
                                            shadows: _textShadows,
                                          ),
                                        ),
                                        if (record.totalEpisodes > 0) ...[
                                          const SizedBox(width: 5),
                                          Text(
                                            '/ ${record.totalEpisodes}',
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.72,
                                              ),
                                              fontSize: 12 * scale,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (showToday) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      _todayText(record),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.9,
                                        ),
                                        fontSize: 12.5 * scale,
                                        fontWeight: FontWeight.w600,
                                        shadows: _textShadows,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _PlusOneButton(
                              size: plusSize,
                              enabled: !record.isCompleted,
                              dot: !record.isCompleted &&
                                  record.watchedEpisodes > 0 &&
                                  !_watchedToday(record),
                              onTap: onWatchNext,
                            ),
                          ],
                        )
                      else
                        // 窄卡片：只留一行进度文字
                        Text(
                          record.totalEpisodes > 0
                              ? '${record.watchedEpisodes} / ${record.totalEpisodes} 集'
                              : '已看 ${record.watchedEpisodes} 集',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 12 * scale,
                            fontWeight: FontWeight.w700,
                            shadows: _textShadows,
                          ),
                        ),
                      if (showPlatform) ...[
                        const SizedBox(height: 8),
                        Center(child: _PlatformPill(text: record.platform!)),
                      ],
                    ],
                  ),
                ),
                if (record.isSample)
                  Positioned(
                    left: pad,
                    top: pad + 30,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        '示例',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                // 底部进度线
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: record.progress,
                    minHeight: 3,
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                    valueColor: AlwaysStoppedAnimation(
                      record.isCompleted
                          ? const Color(0xFF12B886)
                          : theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

const _textShadows = [
  Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 1)),
];

/// 左上角的条目类型图标
class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.kind});

  final SubjectKind kind;

  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      SubjectKind.anime => Icons.live_tv_rounded,
      SubjectKind.real => Icons.theaters_rounded,
      SubjectKind.book => Icons.menu_book_rounded,
      SubjectKind.music => Icons.album_rounded,
      SubjectKind.game => Icons.sports_esports_rounded,
    };
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Icon(icon, size: 16, color: Colors.white),
    );
  }
}

/// 收藏状态小胶囊
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final WatchStatus status;

  @override
  Widget build(BuildContext context) {
    final color = StatusBadge.colorOf(status, Theme.of(context).colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(StatusBadge.iconOf(status), size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            status.label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// 底部平台 / 制作信息胶囊
class _PlatformPill extends StatelessWidget {
  const _PlatformPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// 半透明「+1」按钮
class _PlusOneButton extends StatelessWidget {
  const _PlusOneButton({
    required this.enabled,
    required this.onTap,
    this.dot = false,
    this.size = 46,
  });

  final bool enabled;
  final VoidCallback onTap;
  final bool dot;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.black.withValues(alpha: enabled ? 0.38 : 0.28),
            shape: CircleBorder(
              side: BorderSide(
                color: Colors.white.withValues(alpha: enabled ? 0.62 : 0.3),
                width: 1.5,
              ),
            ),
            child: InkWell(
              onTap: enabled ? onTap : null,
              customBorder: const CircleBorder(),
              child: Center(
                child: enabled
                    ? Text(
                        '+1',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: size * 0.33,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : Icon(
                        Icons.check_rounded,
                        size: size * 0.44,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
              ),
            ),
          ),
          if (dot)
            Positioned(
              left: 2,
              top: 2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: const Color(0xFFFA5252),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black.withValues(alpha: 0.4)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 番剧卡片（列表布局）
class RecordListTile extends StatelessWidget {
  const RecordListTile({
    super.key,
    required this.record,
    required this.onTap,
    required this.onWatchNext,
  });

  final WatchRecord record;
  final VoidCallback onTap;
  final VoidCallback onWatchNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Poster(
            url: record.coverUrl,
            title: record.displayName,
            seed: record.subjectId,
            width: 78,
            height: 112,
            radius: 12,
            showTitle: false,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  record.subName.isEmpty ? ' ' : record.subName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Flexible(
                      child: StatusBadge(status: record.status, compact: true),
                    ),
                    const SizedBox(width: 8),
                    if (record.myRate > 0) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: Color(0xFFF59F00),
                      ),
                      Text(
                        '${record.myRate}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFE08600),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        record.progressText,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: record.progress,
                    minHeight: 5,
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.14),
                    valueColor: AlwaysStoppedAnimation(
                      record.isCompleted
                          ? const Color(0xFF12B886)
                          : theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _WatchNextButton(
            enabled: !record.isCompleted,
            onTap: onWatchNext,
          ),
        ],
      ),
    );
  }
}

class _WatchNextButton extends StatelessWidget {
  const _WatchNextButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: enabled ? scheme.primary : Colors.black.withValues(alpha: 0.4),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: enabled ? onTap : null,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            enabled ? Icons.add_rounded : Icons.check_rounded,
            size: 18,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _LibrarySkeleton extends StatelessWidget {
  const _LibrarySkeleton();

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverAppBar.large(title: Text('番剧')),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 18,
              crossAxisSpacing: 14,
              childAspectRatio: _LibraryPageState._cardAspect,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => const SkeletonBox(radius: 18),
              childCount: 9,
            ),
          ),
        ),
      ],
    );
  }
}
