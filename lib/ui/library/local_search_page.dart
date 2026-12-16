import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/local_models.dart';
import '../../state/providers.dart';
import '../detail/detail_page.dart';
import '../widgets/bits.dart';
import 'library_page.dart' show RecordListTile;

/// 本地搜索页：在已加入的番剧里按名称 / 标签筛选
class LocalSearchPage extends ConsumerStatefulWidget {
  const LocalSearchPage({super.key});

  @override
  ConsumerState<LocalSearchPage> createState() => _LocalSearchPageState();
}

class _LocalSearchPageState extends ConsumerState<LocalSearchPage> {
  final _controller = TextEditingController();
  String _keyword = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<WatchRecord> _apply(List<WatchRecord> records) {
    final k = _keyword.trim().toLowerCase();
    if (k.isEmpty) return records;
    return records.where((r) {
      return r.displayName.toLowerCase().contains(k) ||
          r.name.toLowerCase().contains(k) ||
          r.tags.any((t) => t.toLowerCase().contains(k));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final async = ref.watch(libraryProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 顶部搜索栏
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: '返回',
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => setState(() => _keyword = v),
                      decoration: InputDecoration(
                        hintText: '搜索我的番剧',
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: _keyword.isEmpty
                            ? null
                            : IconButton(
                                tooltip: '清除',
                                icon: const Icon(Icons.close_rounded, size: 20),
                                onPressed: () {
                                  _controller.clear();
                                  setState(() => _keyword = '');
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ),
                error: (e, _) => EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: '加载失败',
                  message: '$e',
                ),
                data: (records) {
                  final visible = _apply(records);
                  if (records.isEmpty) {
                    return const EmptyState(
                      icon: Icons.movie_outlined,
                      title: '还没有番剧',
                      message: '先在首页点「+」添加番剧。',
                    );
                  }
                  if (visible.isEmpty) {
                    return EmptyState(
                      icon: Icons.search_off_rounded,
                      title: '没有找到「$_keyword」',
                      message: '换个关键词，或按标签搜索试试',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final record = visible[index];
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
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
