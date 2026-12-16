import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 拾色器：色相环 + 明度/饱和度方块 + HEX 输入
///
/// 返回用户选定的颜色；取消返回 null。
Future<Color?> showColorPickerDialog(
  BuildContext context, {
  required Color initial,
}) {
  return showDialog<Color>(
    context: context,
    builder: (ctx) => _ColorPickerDialog(initial: initial),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial});

  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  static const _ringSize = 210.0;
  static const _squareSize = _ringSize * 0.62;

  late HSVColor _hsv;
  late TextEditingController _hexController;
  String? _hexError;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initial);
    _hexController = TextEditingController(text: _hexOf(_hsv.toColor()));
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  static String _hexOf(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  void _updateHexFromHsv() {
    final text = _hexOf(_hsv.toColor());
    if (_hexController.text.toUpperCase() != text) {
      _hexController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    if (_hexError != null) setState(() => _hexError = null);
  }

  void _onHexChanged(String value) {
    final cleaned = value.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final parsed = int.tryParse(cleaned, radix: 16);
      if (parsed != null) {
        setState(() {
          _hsv = HSVColor.fromColor(Color(0xFF000000 | parsed));
          _hexError = null;
        });
        return;
      }
    }
    setState(() => _hexError = '请输入 6 位十六进制颜色，如 #FF6699');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _hsv.toColor();

    return AlertDialog(
      title: const Text('自选主题色'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 色相环 + 饱和度/明度（AlertDialog 内部用 IntrinsicWidth，
            // 不能嵌 LayoutBuilder，这里用固定尺寸）
            Center(
              child: SizedBox(
                width: _ringSize,
                height: _ringSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // 色相环
                    GestureDetector(
                      onPanDown: (d) => _pickHue(d.localPosition, _ringSize),
                      onPanUpdate: (d) => _pickHue(d.localPosition, _ringSize),
                      child: CustomPaint(
                        size: const Size.square(_ringSize),
                        painter: _HueRingPainter(),
                      ),
                    ),
                    // 内部方块：饱和度 × 明度
                    GestureDetector(
                      onPanDown: (d) => _pickSV(d.localPosition, _squareSize),
                      onPanUpdate: (d) => _pickSV(d.localPosition, _squareSize),
                      child: CustomPaint(
                        size: const Size.square(_squareSize),
                        painter: _SVSquarePainter(hue: _hsv.hue),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 预览 + HEX
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _hexController,
                    onChanged: _onHexChanged,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: '色值',
                      errorText: _hexError,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '应用后会按 Material 3 自动生成整套配色，浅色与深色模式都会适配。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(color),
          child: const Text('使用这个颜色'),
        ),
      ],
    );
  }

  void _pickHue(Offset local, double size) {
    final center = size / 2;
    final dx = local.dx - center;
    final dy = local.dy - center;
    final angle = math.atan2(dy, dx);
    final hue = (angle * 180 / math.pi + 360) % 360;
    setState(() {
      _hsv = _hsv.withHue(hue);
      _updateHexFromHsv();
    });
  }

  void _pickSV(Offset local, double squareSize) {
    final s = (local.dx / squareSize).clamp(0.0, 1.0);
    final v = (1 - local.dy / squareSize).clamp(0.0, 1.0);
    setState(() {
      _hsv = _hsv.withSaturation(s).withValue(v);
      _updateHexFromHsv();
    });
  }
}

/// 色相环
class _HueRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final ringWidth = radius * 0.17;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringWidth;

    const steps = 360;
    for (var i = 0; i < steps; i++) {
      paint.color = HSVColor.fromAHSV(1, i.toDouble(), 1, 1).toColor();
      final startAngle = (i - 0.6) * 2 * math.pi / steps;
      final sweep = 2 * math.pi / steps * 1.3;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - ringWidth / 2),
        startAngle,
        sweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HueRingPainter oldDelegate) => false;
}

/// 饱和度 × 明度方块
class _SVSquarePainter extends CustomPainter {
  const _SVSquarePainter({required this.hue});

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final pure = HSVColor.fromAHSV(1, hue, 1, 1).toColor();

    // 横向：白 → 纯色
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white, pure],
        ).createShader(rect),
    );
    // 纵向：透明 → 黑
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SVSquarePainter oldDelegate) =>
      oldDelegate.hue != hue;
}
