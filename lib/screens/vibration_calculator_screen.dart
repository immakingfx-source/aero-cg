import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class VibrationCalculatorScreen extends StatefulWidget {
  const VibrationCalculatorScreen({super.key});

  @override
  State<VibrationCalculatorScreen> createState() => _VibrationCalculatorScreenState();
}

class _VibrationCalculatorScreenState extends State<VibrationCalculatorScreen> {
  final _freq1 = TextEditingController();
  final _freq2 = TextEditingController();
  final _freq3 = TextEditingController();
  
  bool _isRotax = true;
  int _cylinders = 4;
  int _blades = 3;
  
  String _result = '';

  void _calculate() {
    final f1 = double.tryParse(_freq1.text) ?? 0;
    final f2 = double.tryParse(_freq2.text) ?? 0;
    final f3 = double.tryParse(_freq3.text) ?? 0;
    
    if (f1 == 0 && f2 == 0 && f3 == 0) return;
    
    List<double> freqs = [f1, f2, f3].where((f) => f > 0).toList();
    freqs.sort((a, b) => b.compareTo(a)); // Сортируем по убыванию

    StringBuffer sb = StringBuffer();
    
    for (double f in freqs) {
      double rpm = f * 60;
      sb.writeln('• $f Гц = ${rpm.toStringAsFixed(0)} об/мин');
      
      if (_isRotax) {
        // Ротакс: редуктор 2.43
        double propRpm = rpm / 2.43;
        sb.writeln('   → Винт: ${propRpm.toStringAsFixed(0)} об/мин');
        if ((rpm - 3000).abs() < 500) {
          sb.writeln('   (Похоже на частоту вспышек двигателя)');
        }
      } else {
        // Лайкоминг/Континенталь: прямой привод
        if (rpm > 2000 && rpm < 2800) {
          sb.writeln('   (Похоже на обороты двигателя)');
        }
      }
      sb.writeln();
    }

    // Проверка на разброс (два близких пика)
    if (freqs.length >= 2) {
      double diff = (freqs[0] - freqs[1]).abs();
      if (diff < 1.5) {
        sb.writeln('⚠ ВНИМАНИЕ: Два близких пика (${freqs[0]} и ${freqs[1]}).');
        sb.writeln('Это может указывать на дисбаланс или нестабильность.');
      }
    }

    setState(() => _result = sb.toString());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Калькулятор вибраций')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              ChoiceChip(
                label: const Text('Ротакс'),
                selected: _isRotax,
                onSelected: (_) => setState(() => _isRotax = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Не Ротакс'),
                selected: !_isRotax,
                onSelected: (_) => setState(() => _isRotax = false),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _freq1,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Параметр 1 (Гц)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _freq2,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Параметр 2 (Гц)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _freq3,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Параметр 3 (Гц)'),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _calculate,
            icon: const Icon(Icons.calculate),
            label: const Text('ПРИКИНУТЬ :)'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.amber,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          const SizedBox(height: 20),
          if (_result.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.panel,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.line),
              ),
              child: Text(
                _result,
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
            ),
        ],
      ),
    );
  }
}