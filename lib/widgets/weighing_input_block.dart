import 'package:flutter/material.dart';

import '../models/my_aircraft.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'silhouette_placeholder.dart';

/// Блок ввода весов: силуэт спереди + три поля, соединённые тонкими
/// линиями с колёсами. Линии считаются от тех же якорных точек, что
/// рисует [SilhouettePlaceholder], поэтому не «уезжают» при смене размера.
class WeighingInputBlock extends StatelessWidget {
  final MyAircraft aircraft;
  final TextEditingController leftCtrl;
  final TextEditingController rightCtrl;
  final TextEditingController thirdCtrl;
  final ValueChanged<String> onLeft;
  final ValueChanged<String> onRight;
  final ValueChanged<String> onThird;

  const WeighingInputBlock({
    super.key,
    required this.aircraft,
    required this.leftCtrl,
    required this.rightCtrl,
    required this.thirdCtrl,
    required this.onLeft,
    required this.onRight,
    required this.onThird,
  });

  static const double _silhouetteHeight = 172;
  static const double _gap = 46;
  static const double _inputsHeight = 96;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _silhouetteHeight + _gap + _inputsHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;

          // Якоря колёс внутри силуэта (те же доли, что в painter).
          final wheelY = _silhouetteHeight * 0.84;
          final anchorThirdY = _silhouetteHeight * 0.90;
          final wheels = <Offset>[
            Offset(w * 0.5 - w * 0.20, wheelY),
            Offset(w * 0.5 + w * 0.20, wheelY),
            Offset(w * 0.5, anchorThirdY),
          ];

          // Центры трёх полей ввода.
          final fieldTop = _silhouetteHeight + _gap;
          final fieldCenters = <Offset>[
            Offset(w * (1 / 6), fieldTop),
            Offset(w * 0.5, fieldTop),
            Offset(w * (5 / 6), fieldTop),
          ];

          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ConnectorPainter(
                    from: wheels,
                    to: fieldCenters,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _silhouetteHeight,
                child: SilhouettePlaceholder(
                  label: aircraft.silhouettePlaceholder.isEmpty
                      ? '${aircraft.typeName} — вид спереди'
                      : aircraft.silhouettePlaceholder,
                  height: _silhouetteHeight,
                  wheelAnchors: wheels,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: fieldTop,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: WeightField(
                        label: aircraft.left.name,
                        controller: leftCtrl,
                        onChanged: onLeft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: WeightField(
                        label: aircraft.right.name,
                        controller: rightCtrl,
                        onChanged: onRight,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: WeightField(
                        label: aircraft.third.name,
                        controller: thirdCtrl,
                        onChanged: onThird,
                        accent: AppColors.amber,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ConnectorPainter extends CustomPainter {
  final List<Offset> from;
  final List<Offset> to;

  _ConnectorPainter({required this.from, required this.to});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.silverDim.withValues(alpha: 0.45)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < from.length && i < to.length; i++) {
      final start = from[i];
      final end = to[i];
      // Лёгкая «шина»: вертикальный сегмент + наклонный участок.
      final knee = Offset(start.dx, (start.dy + end.dy) / 2 + 6);
      final path = Path()
        ..moveTo(start.dx, start.dy + 8)
        ..lineTo(knee.dx, knee.dy)
        ..lineTo(end.dx, end.dy - 2);
      canvas.drawPath(path, paint);
      canvas.drawCircle(end, 1.6, Paint()..color = AppColors.silverDim);
    }
  }

  @override
  bool shouldRepaint(covariant _ConnectorPainter old) =>
      old.from != from || old.to != to;
}
