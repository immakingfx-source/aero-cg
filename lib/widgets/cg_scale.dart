import 'package:flutter/material.dart';

import '../models/cg_result.dart';
import '../theme/app_theme.dart';

/// Горизонтальная шкала %САХ: зелёный конверт + маркер текущего положения.
class CgScale extends StatelessWidget {
  final CgResult? result;
  final double rangeFrom;
  final double rangeTo;

  const CgScale({
    super.key,
    required this.result,
    required this.rangeFrom,
    required this.rangeTo,
  });

  @override
  Widget build(BuildContext context) {
    final pct = result?.cgPercentMac;
    final status = result?.status ?? CgStatus.unknown;
    final marker = _markerColor(status);

    // Рабочий диапазон шкалы чуть шире конверта, чтобы маркер был виден.
    final span = (rangeTo - rangeFrom).clamp(5.0, 60.0);
    final left = rangeFrom - span * 0.35;
    final right = rangeTo + span * 0.35;
    final total = right - left;

    double fraction(double value) => ((value - left) / total).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('ЦЕНТРОВКА, % САХ',
                style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.2,
                    color: AppColors.silverDim,
                    fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(
              pct == null ? '—' : '${pct.toStringAsFixed(1)} %',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: marker),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            return SizedBox(
              height: 54,
              child: Stack(
                children: [
                  // Базовая линия
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 26,
                    child: Container(height: 2, color: AppColors.line),
                  ),
                  // Зелёный конверт
                  Positioned(
                    left: fraction(rangeFrom) * w,
                    width: (fraction(rangeTo) - fraction(rangeFrom)) * w,
                    top: 20,
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.neon.withValues(alpha: 0.18),
                        border: Border.all(
                            color: AppColors.neon.withValues(alpha: 0.7), width: 1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  // Границы конверта
                  _tick(fraction(rangeFrom) * w, 'FWD', alignRight: true),
                  _tick(fraction(rangeTo) * w, 'AFT'),
                  // Маркер
                  if (pct != null)
                    Positioned(
                      left: (fraction(pct) * w - 9).clamp(0.0, w - 18),
                      top: 4,
                      child: Column(
                        children: [
                          Icon(Icons.arrow_drop_down, color: marker, size: 26),
                          Container(
                            width: 2,
                            height: 30,
                            color: marker,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text('${rangeFrom.toStringAsFixed(0)} %',
                style: TextStyle(fontSize: 11, color: AppColors.silverDim)),
            const Spacer(),
            Text('${rangeTo.toStringAsFixed(0)} %',
                style: TextStyle(fontSize: 11, color: AppColors.silverDim)),
          ],
        ),
      ],
    );
  }

  Widget _tick(double left, String label, {bool alignRight = false}) =>
      Positioned(
        left: alignRight ? left - 26 : left,
        top: 38,
        child: SizedBox(
          width: 26,
          child: Text(
            label,
            textAlign: alignRight ? TextAlign.right : TextAlign.left,
            style: const TextStyle(
                fontSize: 9,
                letterSpacing: 0.8,
                color: AppColors.silverDim,
                fontWeight: FontWeight.w700),
          ),
        ),
      );

  static Color _markerColor(CgStatus s) => switch (s) {
        CgStatus.ok => AppColors.neon,
        CgStatus.nearLimit => AppColors.amber,
        CgStatus.outOfEnvelope => AppColors.danger,
        CgStatus.unknown => AppColors.silverDim,
      };
}
