import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/layout.dart';
import '../../data/models/local_models.dart';
import '../library/library_page.dart' show RecordCard, RecordListTile;
import 'bits.dart';

/// 布局预览用的示例记录（纯本地，不联网）
List<WatchRecord> demoRecordsForPreview() {
  final now = DateTime.now();
  const names = <(String, String)>[
    ('星穹回响', 'スターレゾナンス'),
    ('苍蓝协奏曲', '蒼のコンチェルト'),
    ('雨后书店', '雨上がりの書店'),
    ('夜航船与猫', '夜航船と猫'),
    ('第七观测站', '第七観測所'),
    ('纸飞机邮局', '紙飛行機郵便局'),
  ];
  const progress = <(int, int)>[(9, 12), (3, 24), (12, 12), (1, 13), (6, 6), (4, 11)];
  const statuses = [
    WatchStatus.doing,
    WatchStatus.doing,
    WatchStatus.done,
    WatchStatus.wish,
    WatchStatus.done,
    WatchStatus.doing,
  ];
  const platforms = ['TV', 'TV', '剧场版', 'TV', 'OVA', 'TV'];

  return [
    for (var i = 0; i < names.length; i++)
      WatchRecord(
        subjectId: 900000 + i,
        subjectType: SubjectKind.anime.value,
        name: names[i].$2,
        nameCn: names[i].$1,
        coverUrl: null,
        summary: '',
        airDate: null,
        platform: platforms[i],
        totalEpisodes: progress[i].$2,
        score: 8.2 - i * 0.2,
        rank: 0,
        tags: const [],
        status: statuses[i],
        myRate: i == 2 ? 9 : 0,
        myComment: '',
        myTags: const [],
        isPrivate: false,
        watchedEpisodes: progress[i].$1,
        lastWatchedAt: i.isEven
            ? now.subtract(const Duration(hours: 3))
            : now.subtract(const Duration(days: 2)),
        addedAt: now.subtract(Duration(days: 30 - i * 3)),
        updatedAt: now,
        syncState: SyncState.synced,
      ),
  ];
}

/// 中间的大预览：用真实卡片组件渲染当前布局的效果
class LayoutStage extends StatelessWidget {
  const LayoutStage({
    super.key,
    required this.layout,
    this.records,
  });

  final HomeLayout layout;

  /// 预览用的记录；为空时使用内置示例数据
  final List<WatchRecord>? records;

  /// 预览里模拟的手机屏幕尺寸（逻辑像素）
  static const _screen = Size(320, 560);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = (records ?? demoRecordsForPreview()).take(6).toList();

    return Center(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _screen.width,
          height: _screen.height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 模拟首页标题栏
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 10, 6),
                    child: Row(
                      children: [
                        Text(
                          '番剧',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        for (final icon in [
                          Icons.search_rounded,
                          Icons.swap_vert_rounded,
                          Icons.grid_view_rounded,
                          Icons.add_rounded,
                        ])
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Icon(
                              icon,
                              size: 19,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // 模拟状态筛选条
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        const SizedBox(width: 18),
                        AppFilterPill(
                          label: '在看',
                          selected: true,
                          onTap: () {},
                        ),
                        const SizedBox(width: 8),
                        AppFilterPill(
                          label: '想看',
                          selected: false,
                          onTap: () {},
                        ),
                        const SizedBox(width: 8),
                        AppFilterPill(
                          label: '看过',
                          selected: false,
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: KeyedSubtree(
                        key: ValueKey(layout),
                        child: layout.isList
                            ? GridView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  6,
                                  18,
                                  18,
                                ),
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 1,
                                      mainAxisSpacing: 12,
                                      mainAxisExtent: 136,
                                    ),
                                itemCount: shown.length,
                                itemBuilder: (context, index) => RecordListTile(
                                  record: shown[index],
                                  onTap: () {},
                                  onWatchNext: () {},
                                ),
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  6,
                                  18,
                                  18,
                                ),
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: layout.columns,
                                      mainAxisSpacing: 14,
                                      crossAxisSpacing: 12,
                                      childAspectRatio: 0.56,
                                    ),
                                itemCount: shown.length,
                                itemBuilder: (context, index) => RecordCard(
                                  record: shown[index],
                                  onTap: () {},
                                  onWatchNext: () {},
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部滑块胶囊：点击或左右拖动切换布局
class SlidingCapsule<T> extends StatefulWidget {
  const SlidingCapsule({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.height = 46,
  });

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  State<SlidingCapsule<T>> createState() => _SlidingCapsuleState<T>();
}

class _SlidingCapsuleState<T> extends State<SlidingCapsule<T>> {
  int get _index => widget.values.indexOf(widget.selected);

  void _selectAt(double localX, double width) {
    if (widget.values.isEmpty) return;
    final segment = width / widget.values.length;
    final index = (localX / segment).floor().clamp(0, widget.values.length - 1);
    if (index != _index) widget.onChanged(widget.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = widget.values.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final segment = count == 0 ? width : width / count;
        const inset = 4.0;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _selectAt(d.localPosition.dx, width),
          onHorizontalDragUpdate: (d) => _selectAt(d.localPosition.dx, width),
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
            child: Stack(
              children: [
                // 滑块
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  left: _index * segment + inset,
                  top: inset,
                  bottom: inset,
                  width: segment - inset * 2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(
                        widget.height / 2 - inset,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.28,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),
                // 文字
                Row(
                  children: [
                    for (var i = 0; i < count; i++)
                      Expanded(
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style:
                                (i == _index
                                        ? theme.textTheme.labelLarge
                                        : theme.textTheme.labelLarge)
                                    ?.copyWith(
                                      fontWeight: i == _index
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: i == _index
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ) ??
                                const TextStyle(),
                            child: Text(
                              widget.labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 布局选择器：大预览 + 底部滑块胶囊
class LayoutStagePicker extends StatelessWidget {
  const LayoutStagePicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.records,
  });

  final HomeLayout selected;
  final ValueChanged<HomeLayout> onChanged;

  /// 传入则用真实数据预览；为空时用示例数据
  final List<WatchRecord>? records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: LayoutStage(layout: selected, records: records)),
        const SizedBox(height: 14),
        // 当前布局名称与说明
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Column(
            key: ValueKey(selected),
            children: [
              Text(
                selected.label,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                selected.description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SlidingCapsule<HomeLayout>(
          values: HomeLayout.values,
          labels: [for (final l in HomeLayout.values) l.label],
          selected: selected,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
