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
  
  // Выбор двигателя для Ротакса
  String _selectedEngine = '912 S (100 л.с.)';
  final Map<String, double> _rotaxEngines = {
    '912 (80 л.с., 2.27)': 2.27,
    '912 (80 л.с., 2.43)': 2.43,
    '912 S / 912 iS (100 л.с.)': 2.43,
    '914 (115 л.с.)': 2.43,
    '915 iS (141 л.с.)': 2.54,
    '916 iS (160 л.с.)': 2.54,
  };

  int _cylinders = 4;
  int _blades = 3;
  
  String _result = '';

  void _calculate() {
    final f1 = double.tryParse(_freq1.text) ?? 0;
    final f2 = double.tryParse(_freq2.text) ?? 0;
    final f3 = double.tryParse(_freq3.text) ?? 0;
    
    if (f1 == 0 && f2 == 0 && f3 == 0) return;
    
    List<double> freqs = [f1, f2, f3].where((f) => f > 0).toList();
    freqs.sort((a, b) => b.compareTo(a));

    StringBuffer sb = StringBuffer();
    
    for (double f in freqs) {
      double rpm = f * 60;
      sb.writeln('• $f Гц = ${rpm.toStringAsFixed(0)} об/мин');
      
      if (_isRotax) {
        double gearRatio = _rotaxEngines[_selectedEngine] ?? 2.43;
        double propRpm = rpm / gearRatio;
        sb.writeln('   → Винт: ${propRpm.toStringAsFixed(0)} об/мин (ред. $gearRatio)');
        
        // Проверка на дурака для Ротакса (макс 5800)
        if (rpm > 6000) {
          sb.writeln('   ⚠ ВНИМАНИЕ: Обороты выше 6000! Это нехарактерно для Ротакса.');
          sb.writeln('   Возможно, это вибрация от подшипника или ошибка ввода.');
        } else if (rpm > 2000 && rpm < 5800) {
          sb.writeln('   (Похоже на частоту вспышек двигателя)');
        }
      } else {
        // Не Ротакс (Лайкоминг/Континенталь, макс 2700)
        if (rpm > 3000) {
          sb.writeln('   ⚠ ВНИМАНИЕ: Обороты выше 3000! Это нехарактерно для Лайкоминга/Континенталя.');
          sb.writeln('   Возможно, это вибрация от другого узла или ошибка ввода.');
        } else if (rpm > 1000 && rpm < 2800) {
          sb.writeln('   (Похоже на обороты двигателя)');
        }
      }
      sb.writeln();
    }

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
  void dispose() {
    _freq1.dispose();
    _freq2.dispose();
    _freq3.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Калькулятор вибраций')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '💡 Рекомендуемые обороты: Ротакс 2000–2200, Лайкоминг 1000–1500',
            style: TextStyle(fontSize: 12, color: AppColors.amber, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 16),
          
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
          
          if (_isRotax)
            DropdownButtonFormField<String>(
              value: _selectedEngine,
              decoration: const InputDecoration(labelText: 'Модель двигателя (редуктор)'),
              items: _rotaxEngines.keys.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => setState(() => _selectedEngine = v!),
            ),
          
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _blades,
                  decoration: const InputDecoration(labelText: 'Лопастей'),
                  items: [2, 3, 4, 5].map((e) => DropdownMenuItem(value: e, child: Text('$e'))).toList(),
                  onChanged: (v) => setState(() => _blades = v!),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _cylinders,
                  decoration: const InputDecoration(labelText: 'Цилиндров'),
                  items: [2, 4, 6, 8].map((e) => DropdownMenuItem(value: e, child: Text('$e'))).toList(),
                  onChanged: (v) => setState(() => _cylinders = v!),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Введите три параметра с прибора (Гц):', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _FrequencyInput(label: 'Параметр 1', color: Colors.pinkAccent, controller: _freq1),
          const SizedBox(height: 12),
          _FrequencyInput(label: 'Параметр 2', color: Colors.blue, controller: _freq2),
          const SizedBox(height: 12),
          _FrequencyInput(label: 'Параметр 3', color: Colors.teal, controller: _freq3),
          
          const SizedBox(height: 24),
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
              child: Text(_result, style: const TextStyle(fontSize: 14, height: 1.5)),
            ),
        ],
      ),
    );
  }
}

class _FrequencyInput extends StatelessWidget {
  final String label;
  final Color color;
  final TextEditingController controller;

  const _FrequencyInput({required this.label, required this.color, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6, spreadRadius: 1)],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
              decoration: InputDecoration(
                labelText: label,
                labelStyle: const TextStyle(fontSize: 12, color: AppColors.silverDim),
                suffixText: 'Гц',
                suffixStyle: const TextStyle(fontSize: 14, color: AppColors.silverDim),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}