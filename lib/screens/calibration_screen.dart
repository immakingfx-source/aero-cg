import 'package:flutter/material.dart';
import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart';
import '../theme/app_theme.dart'; // Добавлен импорт для цветов

class CalibrationScreen extends StatefulWidget {
  final MyAircraft aircraft;
  const CalibrationScreen({super.key, required this.aircraft});

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  String _selectedSilhouette = 'unknown'; // Для выбора картинки
  final _repo = AircraftRepository();
  
  // Контроллеры для ввода
  late TextEditingController _leftArm;
  late TextEditingController _rightArm;
  late TextEditingController _noseArm;
  late TextEditingController _datumDesc;
  
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _leftArm = TextEditingController(text: widget.aircraft.left.arm.toString());
    _rightArm = TextEditingController(text: widget.aircraft.right.arm.toString());
    _noseArm = TextEditingController(text: widget.aircraft.third.arm.toString());
    _datumDesc = TextEditingController(text: widget.aircraft.datumDescription);
    _selectedSilhouette = widget.aircraft.silhouettePlaceholder;
  }

  @override
  void dispose() {
    _leftArm.dispose();
    _rightArm.dispose();
    _noseArm.dispose();
    _datumDesc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    
    final updated = widget.aircraft.copyWith(
      left: widget.aircraft.left.copyWith(arm: double.tryParse(_leftArm.text) ?? 0),
      right: widget.aircraft.right.copyWith(arm: double.tryParse(_rightArm.text) ?? 0),
      third: widget.aircraft.third.copyWith(arm: double.tryParse(_noseArm.text) ?? 0),
      datumDescription: _datumDesc.text,
      silhouettePlaceholder: _selectedSilhouette,
      armSource: 'Введено вручную',
      calibrated: true,
    );

    await _repo.upsert(updated);
    
    if (mounted) {
      Navigator.of(context).pop(true); // Возвращаем true, чтобы обновить данные
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Замеры')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Введите реальные расстояния (плечи) от точки отсчета (Datum) до каждой стойки в миллиметрах.'),
          const SizedBox(height: 20),
          
          // БЛОК ВЫБОРА СИЛУЭТА ДЛЯ НЕИЗВЕСТНОГО БОРТА
          if (widget.aircraft.templateId == 'unknown') ...[
            const Text(
              'Выберите тип самолета (для картинки):',
              style: TextStyle(color: AppColors.silverDim, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Высокоплан (Cessna)'),
                  selected: _selectedSilhouette == 'c172',
                  onSelected: (val) => setState(() => _selectedSilhouette = 'c172'),
                ),
                ChoiceChip(
                  label: const Text('Низкоплан (Piper)'),
                  selected: _selectedSilhouette == 'pa28',
                  onSelected: (val) => setState(() => _selectedSilhouette = 'pa28'),
                ),
                ChoiceChip(
                  label: const Text('Хвостовая стойка (RV)'),
                  selected: _selectedSilhouette == 'rv7',
                  onSelected: (val) => setState(() => _selectedSilhouette = 'rv7'),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],

          TextField(
            controller: _datumDesc,
            decoration: const InputDecoration(
              labelText: 'Описание точки отсчета (Datum)',
              hintText: 'Например: Фланец винта',
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _leftArm,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Плечо левой стойки (мм)',
              suffixText: 'мм',
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _rightArm,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Плечо правой стойки (мм)',
              suffixText: 'мм',
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _noseArm,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Плечо носовой/хвостовой стойки (мм)',
              suffixText: 'мм',
            ),
          ),
          
          const SizedBox(height: 32),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving 
                ? const CircularProgressIndicator() 
                : const Text('СОХРАНИТЬ ДАННЫЕ'),
          ),
        ],
      ),
    );
  }
}