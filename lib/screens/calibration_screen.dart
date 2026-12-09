import 'package:flutter/material.dart';
import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart';
import '../theme/app_theme.dart';

class CalibrationScreen extends StatefulWidget {
  final MyAircraft aircraft;
  const CalibrationScreen({super.key, required this.aircraft});

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  String _selectedSilhouette = 'unknown';
  final _repo = AircraftRepository();
  
  late TextEditingController _leftArm;
  late TextEditingController _rightArm;
  late TextEditingController _noseArm;
  late TextEditingController _datumDesc;
  late TextEditingController _macLength;
  late TextEditingController _macLePos;
  
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _leftArm = TextEditingController(text: widget.aircraft.left.arm != 0 ? widget.aircraft.left.arm.toString() : '');
    _rightArm = TextEditingController(text: widget.aircraft.right.arm != 0 ? widget.aircraft.right.arm.toString() : '');
    _noseArm = TextEditingController(text: widget.aircraft.third.arm != 0 ? widget.aircraft.third.arm.toString() : '');
    _datumDesc = TextEditingController(text: widget.aircraft.datumDescription);
    _macLength = TextEditingController(text: widget.aircraft.macLength != 0 ? widget.aircraft.macLength.toString() : '');
    _macLePos = TextEditingController(text: widget.aircraft.macLePosition != 0 ? widget.aircraft.macLePosition.toString() : '');
    _selectedSilhouette = widget.aircraft.silhouettePlaceholder;
  }

  @override
  void dispose() {
    _leftArm.dispose();
    _rightArm.dispose();
    _noseArm.dispose();
    _datumDesc.dispose();
    _macLength.dispose();
    _macLePos.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    
    final updated = widget.aircraft.copyWith(
      left: widget.aircraft.left.copyWith(arm: double.tryParse(_leftArm.text) ?? 0),
      right: widget.aircraft.right.copyWith(arm: double.tryParse(_rightArm.text) ?? 0),
      third: widget.aircraft.third.copyWith(arm: double.tryParse(_noseArm.text) ?? 0),
      datumDescription: _datumDesc.text,
      macLength: double.tryParse(_macLength.text) ?? 0,
      macLePosition: double.tryParse(_macLePos.text) ?? 0,
      silhouettePlaceholder: _selectedSilhouette,
      armSource: 'Введено вручную',
      calibrated: true,
    );

    await _repo.upsert(updated);
    
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Замеры')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Введите реальные расстояния (плечи) от точки отсчета (Datum) до каждой стойки в миллиметрах.',
            style: TextStyle(fontSize: 13, color: AppColors.silverDim),
          ),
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
          
          const Text(
            'Плечи стоек (мм):',
            style: TextStyle(color: AppColors.silverDim, fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _leftArm,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Плечо левой стойки',
              suffixText: 'мм',
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _rightArm,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Плечо правой стойки',
              suffixText: 'мм',
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _noseArm,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Плечо носовой/хвостовой стойки',
              suffixText: 'мм',
            ),
          ),
          
          const SizedBox(height: 24),
          const Text(
            'Параметры САХ (для самодельных бортов):',
            style: TextStyle(color: AppColors.silverDim, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _macLength,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Длина САХ (мм)',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _macLePos,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Начало САХ от Datum (мм)',
                  ),
                ),
              ),
            ],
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