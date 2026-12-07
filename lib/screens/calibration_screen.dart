import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart';
import '../theme/app_theme.dart';
import '../viewmodels/calibration_viewmodel.dart';
import '../widgets/common.dart';

/// Экран 3 — мастер калибровки «неизвестного» борта по фотографии.
///
/// Порядок: размах → фото → 2 тапа (опора) → 2 тапа (datum и стойка) → расчёт.
class CalibrationScreen extends StatelessWidget {
  final MyAircraft aircraft;

  const CalibrationScreen({super.key, required this.aircraft});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CalibrationViewModel(AircraftRepository())
        ..attachTo(aircraft),
      child: const _CalibrationView(),
    );
  }
}

class _CalibrationView extends StatefulWidget {
  const _CalibrationView();

  @override
  State<_CalibrationView> createState() => _CalibrationViewState();
}

class _CalibrationViewState extends State<_CalibrationView> {
  final _wingspanCtrl = TextEditingController();
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final vm = context.read<CalibrationViewModel>();
    if (vm.wingspan > 0) {
      _wingspanCtrl.text = vm.wingspan.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _wingspanCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 92,
      );
      if (file == null || !mounted) return;
      context.read<CalibrationViewModel>().setPhoto(file.path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Не удалось получить фото: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CalibrationViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Калибровка')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SectionCard(
            title: 'Шаг 1 · Опорный размер',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _wingspanCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Размах крыла, м',
                    hintText: '11.00',
                  ),
                  onChanged: vm.setWingspan,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Размах нужен как эталон масштаба: по нему пиксели фото '
                  'переводятся в метры.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.silverDim, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Шаг 2 · Фото сбоку',
            trailing: vm.photoPath == null
                ? null
                : TextButton(
                    onPressed: vm.resetTaps,
                    child: const Text('Сбросить отметки'),
                  ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 20),
                        label: const Text('ГАЛЕРЕЯ'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined, size: 20),
                        label: const Text('КАМЕРА'),
                      ),
                    ),
                  ],
                ),
                if (vm.photoPath != null) ...[
                  const SizedBox(height: 12),
                  _PhotoTapper(
                    path: vm.photoPath!,
                    points: [
                      vm.refA,
                      vm.refB,
                      vm.datumPoint,
                      vm.gearPoint,
                    ],
                    onTap: (local, _) => vm.tapAt(local),
                  ),
                  const SizedBox(height: 10),
                  _TapHint(vm: vm),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Шаг 3 · Куда записать плечо',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in StationTarget.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: vm.target == t,
                    onSelected: (_) => vm.setTarget(t),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _ResultPanel(vm: vm),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: vm.canSave && !vm.busy ? _save : null,
            child: vm.busy
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('СОХРАНИТЬ ПЛЕЧО'),
          ),
          if (vm.message != null) ...[
            const SizedBox(height: 10),
            Text(vm.message!,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.amber, height: 1.4)),
          ],
          const SizedBox(height: 10),
          const Text(
            'Точность зависит от перспективы снимка: снимайте строго сбоку, '
            'с большого расстояния (телеобъектив). Результат сверяйте с РЛЭ — '
            'он не заменяет заводскую ведомость.',
            style: TextStyle(fontSize: 11, color: AppColors.silverDim, height: 1.4),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final vm = context.read<CalibrationViewModel>();
    final ok = await vm.save();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vm.message ?? 'Сохранено')),
      );
    }
  }

}

/// Фото с обработкой тапов и маркерами.
class _PhotoTapper extends StatelessWidget {
  final String path;
  final List<Offset?> points;
  final void Function(Offset local, Size size) onTap;

  const _PhotoTapper({
    required this.path,
    required this.points,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return GestureDetector(
            onTapDown: (d) => onTap(d.localPosition, size),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.panelAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(path),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Text('Фото недоступно',
                          style: TextStyle(color: AppColors.silverDim)),
                    ),
                  ),
                  CustomPaint(
                    painter: _MarkerPainter(
                      points: points,
                      size: size,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  final List<Offset?> points;
  final Size size;

  _MarkerPainter({required this.points, required this.size});

  @override
  void paint(Canvas canvas, Size canvasSize) {
    const colors = [
      AppColors.amber, // refA
      AppColors.amber, // refB
      AppColors.neon, // datum
      AppColors.danger, // gear
    ];
    const labels = ['1', '2', 'D', 'G'];

    // Опорный отрезок
    final a = points[0];
    final b = points[1];
    if (a != null && b != null) {
      final paint = Paint()
        ..color = AppColors.amber
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      canvas.drawLine(a, b, paint);
    }

    // Линия datum → стойка
    final d = points[2];
    final g = points[3];
    if (d != null && g != null) {
      final paint = Paint()
        ..color = AppColors.neon
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke;
      canvas.drawLine(d, g, paint);
    }

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      if (p == null) continue;
      final color = colors[i];
      canvas.drawCircle(p, 11, Paint()..color = color.withValues(alpha: 0.18));
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w800),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p + const Offset(8, -20));
    }
  }

  @override
  bool shouldRepaint(covariant _MarkerPainter old) =>
      old.points != points || old.size != size;
}

class _TapHint extends StatelessWidget {
  final CalibrationViewModel vm;
  const _TapHint({required this.vm});

  @override
  Widget build(BuildContext context) {
    final text = switch ((vm.refA, vm.refB, vm.datumPoint, vm.gearPoint)) {
      (null, _, _, _) => 'Тап 1: левый край размаха на фото',
      (_, null, _, _) => 'Тап 2: правый край размаха (опорный отрезок)',
      (_, _, null, _) => 'Тап 3: ТОЧКА DATUM',
      (_, _, _, null) => 'Тап 4: СТОЙКА ШАССИ (или третья точка)',
      _ => 'Все точки отмечены — проверьте расчёт ниже',
    };
    return Row(
      children: [
        const Icon(Icons.touch_app_outlined,
            size: 16, color: AppColors.amber),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontSize: 12, color: AppColors.amber)),
        ),
      ],
    );
  }
}

class _ResultPanel extends StatelessWidget {
  final CalibrationViewModel vm;

  const _ResultPanel({required this.vm});

  @override
  Widget build(BuildContext context) {
    final arm = vm.armMillimeters;
    final err = vm.relativeErrorPercent;

    return SectionCard(
      title: 'Расчёт',
      child: Column(
        children: [
          KvRow('Опорный отрезок',
              vm.referencePixels == null
                  ? '—'
                  : '${vm.referencePixels!.toStringAsFixed(0)} px'),
          KvRow('Масштаб',
              vm.metersPerPixel == null
                  ? '—'
                  : '${(vm.metersPerPixel! * 1000).toStringAsFixed(2)} мм/px'),
          KvRow(
            'Плечо от datum',
            arm == null ? '—' : '${arm.toStringAsFixed(0)} мм '
                '(${(arm / 1000).toStringAsFixed(3)} м)',
            valueColor: arm == null ? AppColors.silverDim : AppColors.neon,
          ),
          KvRow(
            'Оценка погрешности',
            err == null
                ? '—'
                : '±${err.toStringAsFixed(1)} % (ошибка тапа 3 px)',
            valueColor: (err ?? 0) > 5 ? AppColors.danger : AppColors.silver,
          ),
        ],
      ),
    );
  }
}
