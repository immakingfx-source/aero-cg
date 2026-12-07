import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../viewmodels/vibration_viewmodel.dart';
import '../widgets/common.dart';

/// Экран 5 — вибро- и акустическая диагностика (UI-заглушка).
///
/// Реального захвата звука/вибрации нет: графики синтетические.
/// TODO(wave-2): микрофон + FFT, акселерометр, пороги по РЛЭ, сохранение замеров.
class VibrationScreen extends StatelessWidget {
  const VibrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => VibrationViewModel(),
      child: const _VibrationView(),
    );
  }
}

class _VibrationView extends StatelessWidget {
  const _VibrationView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<VibrationViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Вибродиагностика')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SectionCard(
            title: 'Силовая установка',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.5)),
              ),
              child: const Text('ДЕМО-ДАННЫЕ',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppColors.amber)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Двигатель',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.silverDim)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in EngineType.values)
                      ChoiceChip(
                        label: Text(e.label),
                        selected: vm.engine == e,
                        onSelected: (_) => vm.setEngine(e),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Винт',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.silverDim)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in PropType.values)
                      ChoiceChip(
                        label: Text(p.label),
                        selected: vm.prop == p,
                        onSelected: (_) => vm.setProp(p),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      vm.analyzing ? null : vm.runVibrationAnalysis,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('АНАЛИЗ ВИБРАЦИИ',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: vm.analyzing ? null : vm.runMisfireDetection,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.amber,
                    side: const BorderSide(color: AppColors.amber),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('ПРОПУСКИ ЗАЖИГАНИЯ',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ChartCard(vm: vm),
          const SizedBox(height: 14),
          if (vm.verdict.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      size: 18, color: AppColors.silverDim),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(vm.verdict,
                        style: const TextStyle(fontSize: 13, height: 1.4)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            'Модуль в разработке: сейчас строятся синтетические графики для '
            'согласования интерфейса. Реальный анализ потребует доступа к '
            'микрофону и акселерометру, калибровки по РЛЭ двигателя и '
            'справочника допустимых уровней вибрации.',
            style: TextStyle(
                fontSize: 11, color: AppColors.silverDim, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final VibrationViewModel vm;
  const _ChartCard({required this.vm});

  @override
  Widget build(BuildContext context) {
    final isSpectrum = vm.analysisKind == 'vibration';
    final points = isSpectrum ? vm.spectrum : vm.waveform;

    return SectionCard(
      title: isSpectrum
          ? 'Спектр вибрации, Гц'
          : (vm.analysisKind == 'misfire'
              ? 'Осциллограмма воспламенений'
              : 'График'),
      child: SizedBox(
        height: 220,
        child: vm.analyzing
            ? const Center(child: CircularProgressIndicator())
            : (points.isEmpty
                ? const Center(
                    child: Text(
                      'Выберите тип анализа выше',
                      style: TextStyle(
                          fontSize: 13, color: AppColors.silverDim),
                    ),
                  )
                : _chart(points, isSpectrum)),
      ),
    );
  }

  Widget _chart(List<SpectrumPoint> points, bool isSpectrum) {
    final spots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      spots.add(FlSpot(
        isSpectrum ? points[i].frequency : i.toDouble(),
        points[i].amplitude,
      ));
    }

    final maxY = spots.fold<double>(0, (m, s) => s.y > m ? s.y : m);
    final minY = spots.fold<double>(0, (m, s) => s.y < m ? s.y : m);

    return LineChart(
      LineChartData(
        minY: minY - 4,
        maxY: maxY + 6,
        minX: 0,
        maxX: spots.isEmpty ? 1 : spots.last.x,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxY - minY) / 4 == 0
              ? 1
              : (maxY - minY) / 4,
          getDrawingHorizontalLine: (_) => FlLine(
            color: AppColors.line,
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: AppColors.line),
        ),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              getTitlesWidget: (value, meta) => Text(
                value.toStringAsFixed(0),
                style: const TextStyle(
                    fontSize: 9, color: AppColors.silverDim),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: isSpectrum ? 100 : spots.length / 4,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  value.toStringAsFixed(0),
                  style: const TextStyle(
                      fontSize: 9, color: AppColors.silverDim),
                ),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.panelAlt,
            getTooltipItems: (touched) => touched
                .map((t) => LineTooltipItem(
                      '${isSpectrum ? '${t.x.toStringAsFixed(0)} Гц' : 'отсч. ${t.x.toStringAsFixed(0)}'}\n'
                      '${t.y.toStringAsFixed(1)}',
                      const TextStyle(
                          color: AppColors.silver, fontSize: 11),
                    ))
                .toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: !isSpectrum,
            curveSmoothness: 0.15,
            color: isSpectrum ? AppColors.neon : AppColors.amber,
            barWidth: 1.6,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: (isSpectrum ? AppColors.neon : AppColors.amber)
                  .withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}
