import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../data/models/bangumi_models.dart';
import '../../data/models/local_models.dart';
import '../../state/providers.dart';
import '../detail/detail_page.dart';
import '../widgets/bits.dart';
import '../widgets/poster.dart';

/// 搜索页：搜索 Bangumi 条目并加入番剧
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _typeIndex = 0;

  static const _typeOptions = <List<int>>[
    [2],
    [6],
    [2, 6],
  ];
  static const _typeLabels = ['动画', '三次元', '全部'];

  static const _suggestions = [
    '葬送的芙莉莲',
    '胆大党',
    '败犬女主太多了',
    '咒术回战',
    '悠哉日常大王',
    '孤独摇滚',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () {
      ref.read(searchProvider.notifier).search(value, types: _typeOptions[_typeIndex]);
    });
  }

  void _searchKeyword(String keyword) {
    _controller.text = keyword;
    _controller.selection = TextSelection.collapsed(offset: keyword.length);
    ref.read(searchProvider.notifier).search(keyword, types: _typeOptions[_typeIndex]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final search = ref.watch(searchProvider);
    final records = ref.watch(libraryProvider).value ?? const [];
    final inLibrary = {for (final r in records) r.subjectId: r};

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: const Text('添加番剧'),
              actions: [
                if (search.hasSearched)
                  IconButton(
                    tooltip: '清空',
                    icon: const Icon(Icons.clear_all_rounded),
                    onPressed: () {
                      _controller.clear();
                      ref.read(searchProvider.notifier).clear();
                    },
                  ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.pagePadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      onSubmitted: (v) => ref
                          .read(searchProvider.notifier)
                          .search(v, types: _typeOptions[_typeIndex]),
                      decoration: InputDecoration(
                        hintText: '搜索番剧 / 动画 / 电视剧',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: search.isLoading
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (var i = 0; i < _typeLabels.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: AppFilterPill(
                              label: _typeLabels[i],
                              selected: _typeIndex == i,
                              onTap: () {
                                setState(() => _typeIndex = i);
                                ref
                                    .read(searchProvider.notifier)
                                    .setTypes(_typeOptions[i]);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (!search.hasSearched && !search.isLoading)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: '试试搜索',
                      subtitle: '点击关键词快速搜索',
                      padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final keyword in _suggestions)
                            TagPill(
                              label: keyword,
                              onTap: () => _searchKeyword(keyword),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: AppCard(
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '资料与封面来自 Bangumi，点击结果可查看详情并加入番剧。',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (search.error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: AppCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 20,
                          color: theme.colorScheme.error,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '搜索失败',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                search.error!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(searchProvider.notifier)
                              .search(search.query),
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (search.hasSearched &&
                !search.isLoading &&
                search.results.isEmpty &&
                search.error == null)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.search_off_rounded,
                  title: '没有找到相关条目',
                  message: '换个关键词，或者切换条目类型再试一次',
                ),
              ),
            if (search.results.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                sliver: SliverList.separated(
                  itemCount: search.results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final subject = search.results[index];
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
              ),
          ],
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
}

/// 搜索结果条目
class SubjectResultTile extends StatelessWidget {
  const SubjectResultTile({
    super.key,
    required this.subject,
    required this.onTap,
    required this.onQuickAdd,
    this.record,
  });

  final BgmSubject subject;
  final WatchRecord? record;
  final VoidCallback onTap;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Poster(
            url: subject.cover,
            title: subject.displayName,
            seed: subject.id,
            width: 74,
            height: 104,
            radius: 12,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                if (subject.subName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subject.subName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ScorePill(score: subject.score, rank: subject.rank),
                    if (subject.episodesCount > 0)
                      Text(
                        '${subject.episodesCount} 话',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (subject.date != null && subject.date!.isNotEmpty)
                      Text(
                        subject.date!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                if (subject.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in subject.tags.take(4))
                        TagPill(label: tag, dense: true),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          record != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: StatusBadge(status: record!.status, compact: true),
                )
              : IconButton.filledTonal(
                  tooltip: '加入番剧',
                  onPressed: onQuickAdd,
                  icon: const Icon(Icons.add_rounded, size: 20),
                ),
        ],
      ),
    );
  }
}
