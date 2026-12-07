import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../models/my_aircraft.dart';
import 'silhouette_placeholder.dart';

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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 1. СИЛУЭТ СВЕРХУ
        SilhouettePlaceholder(
          templateId: aircraft.templateId,
          height: 180,
        ),
        const SizedBox(height: 16),
        
        // Текст под картинкой (MTOW и т.д.)
        Text(
          '${aircraft.typeName}  •  MTOW ${aircraft.mtow.toStringAsFixed(0)} кг',
          style: const TextStyle(color: AppColors.silverDim, fontSize: 13),
        ),
        const SizedBox(height: 24),

        // 2. ТРЕУГОЛЬНИК КРУЖОЧКОВ (Нос сверху, Левая/Правая снизу)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Нос (Сверху)
            _BigCircleField(
              label: 'НОС',
              controller: thirdCtrl,
              onChanged: onThird,
              accent: true,
            ),
          ],
        ),
        const SizedBox(height: 20),
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Левая
            _BigCircleField(
              label: 'ЛЕВАЯ',
              controller: leftCtrl,
              onChanged: onLeft,
            ),
            // Правая
            _BigCircleField(
              label: 'ПРАВАЯ',
              controller: rightCtrl,
              onChanged: onRight,
            ),
          ],
        ),
      ],
    );
  }
}

/// Виджет для рисования круга с полем ввода внутри
class _BigCircleField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool accent;

  const _BigCircleField({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ? AppColors.amber : AppColors.silver;

    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.silverDim,
            fontSize: 11,
            letterSpacing: 1.2,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.8), width: 2),
            color: Colors.black.withValues(alpha: 0.3),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.1),
                blurRadius: 10,
                spreadRadius: 2,
              )
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Center(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                style: const TextStyle(
                  fontSize: 24, 
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: '0',
                  hintStyle: const TextStyle(color: Colors.white30),
                  suffixText: 'кг',
                  suffixStyle: TextStyle(fontSize: 12, color: color.withValues(alpha: 0.7)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}