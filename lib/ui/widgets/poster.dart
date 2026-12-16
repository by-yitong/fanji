import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// 封面组件：加载失败或无封面时回退为渐变海报
class Poster extends StatelessWidget {
  const Poster({
    super.key,
    required this.url,
    required this.title,
    required this.seed,
    this.width,
    this.height,
    this.radius = 14,
    this.fit = BoxFit.cover,
    this.showTitle = true,
  });

  final String? url;
  final String title;
  final int seed;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final gradient = AppTheme.posterGradient(seed);
    final fallback = _FallbackPoster(
      title: title,
      gradient: gradient,
      showTitle: showTitle,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url == null || url!.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: url!,
                fit: fit,
                fadeInDuration: const Duration(milliseconds: 220),
                placeholder: (_, _) => _GradientBox(gradient: gradient),
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _GradientBox extends StatelessWidget {
  const _GradientBox({required this.gradient});
  final List<Color> gradient;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
  }
}

class _FallbackPoster extends StatelessWidget {
  const _FallbackPoster({
    required this.title,
    required this.gradient,
    required this.showTitle,
  });

  final String title;
  final List<Color> gradient;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final first = title.trim().isEmpty ? '?' : title.trim().characters.first;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 装饰圆
          Positioned(
            right: -18,
            top: -18,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
          ),
          Positioned(
            left: -24,
            bottom: -30,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          if (!showTitle)
            Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest.shortestSide;
                  return Text(
                    first,
                    style: TextStyle(
                      fontSize: (size * 0.36).clamp(18.0, 64.0),
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.92),
                      height: 1,
                    ),
                  );
                },
              ),
            ),
          if (showTitle)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    first,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.95),
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.92),
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 骨架屏占位块
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.radius = 12,
  });

  final double? width;
  final double? height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.05 + 0.07 * _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: base.withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}
