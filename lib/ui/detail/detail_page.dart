import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../data/models/bangumi_models.dart';
import '../../data/models/local_models.dart';
import '../../state/providers.dart';
import '../widgets/bits.dart';
import '../widgets/poster.dart';
import 'review_sheet.dart';

/// 从番剧列表中查找记录
WatchRecord? findRecord(List<WatchRecord> records, int subjectId) {
  for (final r in records) {
    if (r.subjectId == subjectId) return r;
  }
  return null;
}

/// 条目详情页
class DetailPage extends ConsumerStatefulWidget {
  const DetailPage({
    super.key,
    required this.subjectId,
    this.preview,
  });

  final int subjectId;

  /// 未加入番剧时用于展示的条目信息
  final BgmSubject? preview;

  @override
  ConsumerState<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends ConsumerState<DetailPage> {
  BgmSubject? _remote;
  bool _loadingRemote = false;
  bool _summaryExpanded = false;

  @override
  void initState() {
    super.initState();
    _remote = widget.preview;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrap();
    });
  }

  Future<void> _bootstrap() async {
    final records = ref.read(libraryProvider).value ?? const [];
    final record = findRecord(records, widget.subjectId);

    if (record != null) {
      await ref
          .read(libraryProvider.notifier)
          .ensureEpisodes(widget.subjectId);
    } else if (_remote == null || _remote!.summary.isEmpty) {
      await _fetchRemote();
    }
  }

  Future<void> _fetchRemote() async {
    if (_loadingRemote) return;
    setState(() => _loadingRemote = true);
    try {
      final subject =
          await ref.read(apiProvider).getSubject(widget.subjectId);
      if (mounted) setState(() => _remote = subject);
    } catch (_) {
      // 忽略：保持已有信息
    } finally {
      if (mounted) setState(() => _loadingRemote = false);
    }
  }

  @override
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final records = ref.watch(libraryProvider).value ?? const [];
    final record = findRecord(records, widget.subjectId);
    final episodesAsync = ref.watch(episodesProvider(widget.subjectId));

    final title = record?.displayName ??
        _remote?.displayName ??
        '条目 ${widget.subjectId}';
    final subTitle = record?.subName ?? _remote?.subName ?? '';
    final cover = record?.coverUrl ?? _remote?.cover;
    final summary = record?.summary ?? _remote?.summary ?? '';
    final score = record?.score ?? _remote?.score ?? 0;
    final rank = record?.rank ?? _remote?.rank ?? 0;
    final tags = record?.tags ?? _remote?.tags ?? const <String>[];
    final airDate = record?.airDate ?? _remote?.date;
    final platform = record?.platform ?? _remote?.platform;
    final kind = record?.kind ?? _remote?.kind ?? SubjectKind.anime;
    final totalEpisodes =
        record?.totalEpisodes ?? _remote?.episodesCount ?? 0;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 330,
            backgroundColor: theme.scaffoldBackgroundColor,
            actions: [
              IconButton(
                tooltip: '在 Bangumi 打开',
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: () => _openBangumi(widget.subjectId),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (value) => _onMenu(value, record),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'refresh',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.refresh_rounded, size: 20),
                      title: Text('刷新资料'),
                    ),
                  ),
                  if (record != null)
                    const PopupMenuItem(
                      value: 'sync',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.cloud_upload_outlined, size: 20),
                        title: Text('同步到 Bangumi'),
                      ),
                    ),
                  if (record != null)
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.delete_outline_rounded, size: 20),
                        title: Text('从番剧移除'),
                      ),
                    ),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _Header(
                cover: cover,
                title: title,
                subtitle: subTitle,
                seed: widget.subjectId,
                score: score,
                rank: rank,
                kind: kind,
                airDate: airDate,
                platform: platform,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: record == null
                  ? _AddToLibraryCard(
                      subject: _remote,
                      onAdd: _addToLibrary,
                      loading: _loadingRemote,
                    )
                  : _ProgressCard(
                      record: record,
                      onWatchNext: () => _watchNext(record),
                      onMarkAll: (watched) => _setAll(record, watched),
                      onPickProgress: () => _showProgressPicker(
                        record,
                        (episodesAsync.value ?? const [])
                            .where((e) => e.type == 0)
                            .toList()
                          ..sort((a, b) => a.sort.compareTo(b.sort)),
                      ),
                    ),
            ),
          ),
          if (record != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: _StatusSelector(
                  current: record.status,
                  onChanged: (status) => ref
                      .read(libraryProvider.notifier)
                      .updateRecord(record.subjectId, status: status),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SectionHeader(
              title: '章节',
              subtitle: episodesAsync.hasValue
                  ? '已看 ${episodesAsync.value!.where((e) => e.watched && e.type == 0).length} / ${episodesAsync.value!.where((e) => e.type == 0).length}'
                  : null,
              trailing: record == null
                  ? null
                  : TextButton(
                      onPressed: () => ref
                          .read(libraryProvider.notifier)
                          .ensureEpisodes(widget.subjectId, force: true),
                      child: const Text('重新获取'),
                    ),
            ),
          ),
          SliverToBoxAdapter(
            child: episodesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SkeletonBox(width: 52, height: 44, radius: 12),
                    SkeletonBox(width: 52, height: 44, radius: 12),
                    SkeletonBox(width: 52, height: 44, radius: 12),
                    SkeletonBox(width: 52, height: 44, radius: 12),
                    SkeletonBox(width: 52, height: 44, radius: 12),
                    SkeletonBox(width: 52, height: 44, radius: 12),
                  ],
                ),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '章节获取失败：$e',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              data: (episodes) {
                final main = episodes.where((e) => e.type == 0).toList();
                final others = episodes.where((e) => e.type != 0).toList();
                if (episodes.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      record == null
                          ? '加入番剧后会自动获取章节列表'
                          : '暂无章节数据，可以点击「重新获取」',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (main.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _EpisodeGrid(
                          episodes: main,
                          enabled: record != null,
                          onTap: (ep) => _onEpisodeTap(record, ep, main),
                          onWatchUpTo: (ep) => _watchUpTo(record, ep),
                        ),
                      ),
                    if (others.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                        child: Text(
                          '其他章节',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _EpisodeGrid(
                          episodes: others,
                          enabled: record != null,
                          onTap: (ep) => _onEpisodeTap(record, ep, main),
                          onWatchUpTo: (ep) => _watchUpTo(record, ep),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          if (record != null) ...[
            const SliverToBoxAdapter(
              child: SectionHeader(title: '我的评价'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ReviewCard(
                  record: record,
                  onEdit: () => _editReview(record),
                ),
              ),
            ),
          ],
          if (summary.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: SectionHeader(title: '简介'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AppCard(
                  onTap: () =>
                      setState(() => _summaryExpanded = !_summaryExpanded),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: Text(
                          summary,
                          maxLines: _summaryExpanded ? null : 5,
                          overflow: _summaryExpanded
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _summaryExpanded ? '收起' : '展开全部',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: SectionHeader(title: '标签'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in tags.take(20)) TagPill(label: tag),
                  ],
                ),
              ),
            ),
          ],
          if (totalEpisodes > 0 || airDate != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: AppCard(
                  child: Column(
                    children: [
                      if (totalEpisodes > 0)
                        _InfoRow(label: '总集数', value: '$totalEpisodes'),
                      if (airDate != null && airDate.isNotEmpty)
                        _InfoRow(label: '放送日期', value: airDate),
                      if (platform != null && platform.isNotEmpty)
                        _InfoRow(label: '平台', value: platform),
                      _InfoRow(label: '类型', value: kind.label),
                      _InfoRow(label: 'Bangumi ID', value: '${widget.subjectId}'),
                    ],
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 60)),
        ],
      ),
    );
  }

  // ------------------------- 操作 -------------------------

  Future<void> _addToLibrary(WatchStatus status) async {
    final subject = _remote;
    if (subject == null) return;
    await ref.read(libraryProvider.notifier).addSubject(subject, status: status);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已加入番剧（${status.label}）')),
    );
    await ref.read(libraryProvider.notifier).ensureEpisodes(widget.subjectId);
  }

  Future<void> _watchNext(WatchRecord record) async {
    final before = record.watchedEpisodes;
    final updated =
        await ref.read(libraryProvider.notifier).watchNext(record.subjectId);
    if (!mounted || updated == null) return;
    if (updated.watchedEpisodes == before) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已经全部看完了')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已看到第 ${updated.watchedEpisodes} 集'),
        duration: const Duration(milliseconds: 1200),
      ),
    );
  }

  Future<void> _toggleEpisode(
    WatchRecord? record,
    EpisodeRecord episode,
    bool watched,
  ) async {
    if (record == null) return;
    await ref
        .read(libraryProvider.notifier)
        .setEpisodeWatched(record.subjectId, episode.id, watched);
  }

  /// 点击章节：弹出操作菜单
  Future<void> _onEpisodeTap(
    WatchRecord? record,
    EpisodeRecord episode,
    List<EpisodeRecord> allMain,
  ) async {
    if (record == null) return;
    final index = allMain.indexWhere((e) => e.id == episode.id);
    final epNo = index >= 0 ? index + 1 : episode.sort.round();

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.onSurface.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    '第 $epNo 集',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(width: 8),
                  if (episode.displayName.isNotEmpty)
                    Expanded(
                      child: Text(
                        episode.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.playlist_add_check_rounded),
              title: const Text('看到这一集'),
              subtitle: const Text('把前面未看的全部标记为已看'),
              onTap: () => Navigator.of(ctx).pop('upTo'),
            ),
            ListTile(
              leading: Icon(
                episode.watched
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
              ),
              title: Text(episode.watched ? '取消这一集的标记' : '只标记这一集'),
              onTap: () => Navigator.of(ctx).pop('toggle'),
            ),
            const Divider(height: 8),
            ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('设置进度到第 N 集'),
              subtitle: const Text('直接跳到任意集数'),
              onTap: () => Navigator.of(ctx).pop('slider'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    switch (action) {
      case 'upTo':
        await _watchUpTo(record, episode);
      case 'toggle':
        await _toggleEpisode(record, episode, !episode.watched);
      case 'slider':
        await _showProgressPicker(record, allMain);
    }
  }

  /// 进度滑块：直接设置已看到第 N 集
  Future<void> _showProgressPicker(
    WatchRecord record,
    List<EpisodeRecord> allMain,
  ) async {
    if (allMain.isEmpty) return;
    final max = allMain.length;
    final current = allMain.where((e) => e.watched).length;
    var value = current.clamp(0, max).toDouble();

    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(ctx)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  '已看到第 ${value.round()} 集',
                  style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '共 $max 集 · 还差 ${max - value.round()} 集',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                Slider(
                  value: value,
                  min: 0,
                  max: max.toDouble(),
                  divisions: max,
                  label: '${value.round()}',
                  onChanged: (v) => setSheetState(() => value = v),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(0),
                      child: const Text('清空进度'),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('取消'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(value.round()),
                          child: const Text('确定'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;

    await ref.read(libraryProvider.notifier).setProgressTo(record.subjectId, picked);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(picked == 0 ? '已清空进度' : '进度已设为第 $picked 集'),
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  Future<void> _watchUpTo(WatchRecord? record, EpisodeRecord episode) async {
    if (record == null) return;
    await ref
        .read(libraryProvider.notifier)
        .watchUpTo(record.subjectId, episode.sort);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已看到第 ${episode.sortLabel} 集')),
    );
  }

  Future<void> _setAll(WatchRecord record, bool watched) async {
    await ref
        .read(libraryProvider.notifier)
        .setAllWatched(record.subjectId, watched);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(watched ? '已标记全部为看过' : '已取消全部标记')),
    );
  }

  Future<void> _editReview(WatchRecord record) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => ReviewSheet(record: record),
    );
  }

  Future<void> _onMenu(String value, WatchRecord? record) async {
    switch (value) {
      case 'refresh':
        if (record != null) {
          await ref
              .read(libraryProvider.notifier)
              .refreshMetadata(widget.subjectId);
        } else {
          await _fetchRemote();
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('资料已刷新')),
          );
        }
      case 'sync':
        if (record == null) return;
        final settings = ref.read(settingsProvider);
        if (!settings.isLoggedIn) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('请先在「我的」页面登录 Bangumi')),
          );
          return;
        }
        try {
          await ref.read(syncServiceProvider).pushRecord(record);
          await ref
              .read(libraryProvider.notifier)
              .updateRecord(record.subjectId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('已同步到 Bangumi')),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('同步失败：$e')),
            );
          }
        }
      case 'delete':
        if (record == null) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('从番剧移除'),
            content: Text('确定要移除「${record.displayName}」吗？本地观看记录会一并删除。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('移除'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await ref.read(libraryProvider.notifier).remove(record.subjectId);
          if (mounted) Navigator.of(context).pop();
        }
    }
  }

  Future<void> _openBangumi(int subjectId) async {
    final uri = Uri.parse('https://bgm.tv/subject/$subjectId');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// 顶部区域
class _Header extends StatelessWidget {
  const _Header({
    required this.cover,
    required this.title,
    required this.subtitle,
    required this.seed,
    required this.score,
    required this.rank,
    required this.kind,
    this.airDate,
    this.platform,
  });

  final String? cover;
  final String title;
  final String subtitle;
  final int seed;
  final double score;
  final int rank;
  final SubjectKind kind;
  final String? airDate;
  final String? platform;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (cover != null)
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Poster(
              url: cover,
              title: title,
              seed: seed,
              radius: 0,
              showTitle: false,
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppTheme.posterGradient(seed),
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.35),
                Colors.black.withValues(alpha: 0.25),
                theme.scaffoldBackgroundColor,
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 18,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Hero(
                tag: 'poster-$seed',
                child: Poster(
                  url: cover,
                  title: title,
                  seed: seed,
                  width: 112,
                  height: 158,
                  radius: 16,
                  showTitle: false,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ScorePill(score: score, rank: rank),
                          _MetaPill(label: kind.label),
                          if (platform != null && platform!.isNotEmpty)
                            _MetaPill(label: platform!),
                        ],
                      ),
                    ],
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

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 进度卡片
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.record,
    required this.onWatchNext,
    required this.onMarkAll,
    required this.onPickProgress,
  });

  final WatchRecord record;
  final VoidCallback onWatchNext;
  final ValueChanged<bool> onMarkAll;
  final VoidCallback onPickProgress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: record.progress),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: CircularProgressIndicator(
                          value: value,
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          backgroundColor: theme.colorScheme.primary
                              .withValues(alpha: 0.14),
                        ),
                      ),
                      Text(
                        '${(value * 100).round()}%',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.progressText,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      record.isCompleted
                          ? '已看完'
                          : record.totalEpisodes > 0
                              ? '还差 ${record.totalEpisodes - record.watchedEpisodes} 集'
                              : '暂无集数信息',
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
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: record.isCompleted ? null : onWatchNext,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text('看一集'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: onPickProgress,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('设进度'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => onMarkAll(!record.isCompleted),
              child: Text(record.isCompleted ? '重置进度' : '全部看完'),
            ),
          ),
        ],
      ),
    );
  }
}

/// 状态选择
class _StatusSelector extends StatelessWidget {
  const _StatusSelector({required this.current, required this.onChanged});

  final WatchStatus current;
  final ValueChanged<WatchStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kStatusOrder.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final status = kStatusOrder[index];
          final selected = status == current;
          final color = StatusBadge.colorOf(status, theme.colorScheme);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: selected
                  ? color
                  : theme.colorScheme.onSurface.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () => onChanged(status),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        StatusBadge.iconOf(status),
                        size: 16,
                        color: selected
                            ? Colors.white
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        status.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: selected
                              ? Colors.white
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 章节网格
class _EpisodeGrid extends StatelessWidget {
  const _EpisodeGrid({
    required this.episodes,
    required this.enabled,
    required this.onTap,
    required this.onWatchUpTo,
  });

  final List<EpisodeRecord> episodes;
  final bool enabled;
  final ValueChanged<EpisodeRecord> onTap;
  final ValueChanged<EpisodeRecord> onWatchUpTo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: episodes.map((episode) {
        final watched = episode.watched;
        return Tooltip(
          message: episode.displayName.isEmpty
              ? '第 ${episode.sortLabel} 集'
              : '第 ${episode.sortLabel} 集 · ${episode.displayName}',
          child: GestureDetector(
            onLongPress: enabled ? () => onWatchUpTo(episode) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              width: 52,
              height: 44,
              decoration: BoxDecoration(
                color: watched
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: enabled ? () => onTap(episode) : null,
                  child: Center(
                    child: Text(
                      episode.sortLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: watched
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// 我的评价卡片
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.record, required this.onEdit});

  final WatchRecord record;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasReview = record.myRate > 0 ||
        record.myComment.isNotEmpty ||
        record.myTags.isNotEmpty;

    return AppCard(
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.edit_note_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                hasReview ? '编辑评价' : '添加评价',
                style: theme.textTheme.labelLarge,
              ),
              const Spacer(),
              if (record.isPrivate)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          if (hasReview) ...[
            const SizedBox(height: 14),
            if (record.myRate > 0)
              Row(
                children: [
                  for (var i = 1; i <= 10; i++)
                    Icon(
                      i <= record.myRate
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 18,
                      color: i <= record.myRate
                          ? const Color(0xFFFFC53D)
                          : theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.4),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    '${record.myRate} 分',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            if (record.myComment.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(record.myComment, style: theme.textTheme.bodyMedium),
            ],
            if (record.myTags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in record.myTags)
                    TagPill(label: tag, dense: true),
                ],
              ),
            ],
          ] else ...[
            const SizedBox(height: 8),
            Text(
              '记录你的评分、短评和标签，会随同步上传到 Bangumi',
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

/// 未加入番剧时的操作卡片
class _AddToLibraryCard extends StatelessWidget {
  const _AddToLibraryCard({
    required this.subject,
    required this.onAdd,
    required this.loading,
  });

  final BgmSubject? subject;
  final ValueChanged<WatchStatus> onAdd;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading && subject == null) {
      return const AppCard(
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('正在获取条目信息…'),
          ],
        ),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('加入番剧', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            '选择收藏状态，之后可以随时修改',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in kStatusOrder)
                FilledButton.tonalIcon(
                  onPressed: () => onAdd(status),
                  icon: Icon(StatusBadge.iconOf(status), size: 16),
                  label: Text(status.label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
