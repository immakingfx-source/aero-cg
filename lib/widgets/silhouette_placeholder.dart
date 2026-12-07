import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Пока нет реальных SVG-силуэтов — рисуем честную заглушку:
/// рамка + вид спереди + подпись типа. Позже заменяется на картинку.
class SilhouettePlaceholder extends StatelessWidget {
  final String label;
  final double height;
  final bool compact;
  final List<Offset>? wheelAnchors;

  const SilhouettePlaceholder({
    super.key,
    required this.label,
    this.height = 150,
    this.compact = false,
    this.wheelAnchors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.panelAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _FrontViewPainter(
                anchors: wheelAnchors,
                compact: compact,
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 8,
            child: Text(
              'PLACEHOLDER',
              style: TextStyle(
                fontSize: 9,
                letterSpacing: 1.6,
                color: AppColors.silverDim.withValues(alpha: 0.9),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 12 : 14,
                color: AppColors.silver,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FrontViewPainter extends CustomPainter {
  final List<Offset>? anchors;
  final bool compact;
  _FrontViewPainter({this.anchors, required this.compact});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = AppColors.silver.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 1.4 : 1.8
      ..strokeCap = StrokeCap.round;

    final cx = size.width / 2;
    final top = size.height * 0.20;
    final bottom = size.height * 0.74;
    final wingY = size.height * 0.42;

    // Крыло (вид спереди)
    canvas.drawLine(
      Offset(cx - size.width * 0.40, wingY + 6),
      Offset(cx - size.width * 0.06, wingY),
      stroke,
    );
    canvas.drawLine(
      Offset(cx + size.width * 0.06, wingY),
      Offset(cx + size.width * 0.40, wingY + 6),
      stroke,
    );

    // Фюзеляж
    final body = Path()
      ..moveTo(cx - size.width * 0.055, top)
      ..lineTo(cx + size.width * 0.055, top)
      ..lineTo(cx + size.width * 0.045, bottom)
      ..lineTo(cx - size.width * 0.045, bottom)
      ..close();
    canvas.drawPath(body, stroke);

    // Стойки шасси
    canvas.drawLine(Offset(cx - size.width * 0.035, bottom),
        Offset(cx - size.width * 0.20, size.height * 0.84), stroke);
    canvas.drawLine(Offset(cx + size.width * 0.035, bottom),
        Offset(cx + size.width * 0.20, size.height * 0.84), stroke);
    canvas.drawLine(
        Offset(cx, bottom), Offset(cx, size.height * 0.90), stroke);

    // Колёса
    final wheel = Paint()..color = AppColors.steel;
    final points = anchors ??
        [
          Offset(cx - size.width * 0.20, size.height * 0.84),
          Offset(cx + size.width * 0.20, size.height * 0.84),
          Offset(cx, size.height * 0.90),
        ];
    for (final p in points) {
      canvas.drawCircle(p, compact ? 5 : 7, wheel);
      canvas.drawCircle(p, compact ? 2 : 3, Paint()..color = AppColors.matte);
    }
  }

  @override
  bool shouldRepaint(covariant _FrontViewPainter old) =>
      old.anchors != anchors || old.compact != compact;
}
