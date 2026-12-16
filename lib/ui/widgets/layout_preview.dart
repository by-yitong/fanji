import 'package:material_ui/material_ui.dart';

import '../../core/layout.dart';
import '../../core/theme.dart';

/// 首页布局的迷你预览（纯本地绘制，不联网）
class LayoutPreview extends StatelessWidget {
  const LayoutPreview({
    super.key,
    required this.layout,
    this.selected = false,
    this.onTap,
  });

  final HomeLayout layout;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.45);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: AspectRatio(
          aspectRatio: 0.66,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 模拟标题栏
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: layout.isList
                    ? _ListMock(theme: theme)
                    : _GridMock(theme: theme, columns: layout.columns),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GridMock extends StatelessWidget {
  const _GridMock({required this.theme, required this.columns});

  final ThemeData theme;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var row = 0; row < 3; row++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (var i = 0; i < columns; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i == columns - 1 ? 0 : 5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _PosterBlock(seed: row * columns + i),
                            ),
                            const SizedBox(height: 3),
                            _Line(theme: theme, widthFactor: 0.82),
                            const SizedBox(height: 2),
                            _Line(theme: theme, widthFactor: 0.5, dim: true),
                          ],
                        ),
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

class _ListMock extends StatelessWidget {
  const _ListMock({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 0.7,
                    child: _PosterBlock(seed: i),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        _Line(theme: theme, widthFactor: 0.9),
                        const SizedBox(height: 4),
                        _Line(theme: theme, widthFactor: 0.55, dim: true),
                        const Spacer(),
                        Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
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

class _PosterBlock extends StatelessWidget {
  const _PosterBlock({required this.seed});

  final int seed;

  @override
  Widget build(BuildContext context) {
    final gradient = AppTheme.posterGradient(seed + 3);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.theme,
    required this.widthFactor,
    this.dim = false,
  });

  final ThemeData theme;
  final double widthFactor;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 3,
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface
              .withValues(alpha: dim ? 0.16 : 0.34),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// 布局选择器：四宫格预览 + 名称
class LayoutPicker extends StatelessWidget {
  const LayoutPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final HomeLayout selected;
  final ValueChanged<HomeLayout> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 0.58,
      children: [
        for (final layout in HomeLayout.values)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LayoutPreview(
                  layout: layout,
                  selected: selected == layout,
                  onTap: () => onChanged(layout),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    selected == layout
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 16,
                    color: selected == layout
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    layout.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(left: 22),
                child: Text(
                  layout.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
