import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum EngineType { rotax912, lycoming, continental }

enum PropType { twoBlades, threeBlades }

extension EngineTypeX on EngineType {
  String get label => switch (this) {
        EngineType.rotax912 => 'Rotax 912',
        EngineType.lycoming => 'Lycoming O-360',
        EngineType.continental => 'Continental IO-360',
      };

  /// Кол-во цилиндров — влияет на частоты «пропусков».
  int get cylinders => switch (this) {
        EngineType.rotax912 => 4,
        EngineType.lycoming => 4,
        EngineType.continental => 4,
      };

  /// Обороты максимальной мощности, об/мин.
  int get maxRpm => switch (this) {
        EngineType.rotax912 => 5800,
        EngineType.lycoming => 2700,
        EngineType.continental => 2800,
      };
}

extension PropTypeX on PropType {
  String get label =>
      this == PropType.twoBlades ? '2 лопасти' : '3 лопасти';
  int get blades => this == PropType.twoBlades ? 2 : 3;
}

/// Точка спектра: частота (Гц) и амплитуда (дБ условно).
class SpectrumPoint {
  final double frequency;
  final double amplitude;
  const SpectrumPoint(this.frequency, this.amplitude);
}

/// MVVM: экран вибро-/акустической диагностики.
///
/// ВАЖНО: реального захвата звука/акселерометра здесь нет.
/// Данные синтетические — экран нужен, чтобы согласовать UI и графики.
/// TODO(wave-2): microphones/audio stream + FFT (fftea), IMU-канал,
/// пороги по РЛЭ двигателя, сохранение замеров в JSON.
class VibrationViewModel extends ChangeNotifier {
  EngineType _engine = EngineType.rotax912;
  PropType _prop = PropType.twoBlades;

  bool _analyzing = false;
  String? _analysisKind; // 'vibration' | 'misfire'

  List<SpectrumPoint> _spectrum = const [];
  List<SpectrumPoint> _waveform = const [];
  String _verdict = '';

  EngineType get engine => _engine;
  PropType get prop => _prop;
  bool get analyzing => _analyzing;
  String? get analysisKind => _analysisKind;
  List<SpectrumPoint> get spectrum => _spectrum;
  List<SpectrumPoint> get waveform => _waveform;
  String get verdict => _verdict;
  bool get hasData => _spectrum.isNotEmpty || _waveform.isNotEmpty;

  void setEngine(EngineType e) {
    _engine = e;
    _clear();
  }

  void setProp(PropType p) {
    _prop = p;
    _clear();
  }

  void _clear() {
    _spectrum = const [];
    _waveform = const [];
    _verdict = '';
    _analysisKind = null;
    notifyListeners();
  }

  /// «Анализ вибрации»: синтетический спектр с гармониками винта.
  Future<void> runVibrationAnalysis() async {
    _analyzing = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 600));

    final rng = _Lcg(42);
    final rpm = _engine.maxRpm * 0.75;
    final shaftHz = rpm / 60.0;
    final bladeHz = shaftHz * _prop.blades;

    final points = <SpectrumPoint>[];
    for (var f = 5.0; f <= 400.0; f += 2.5) {
      var amp = 8 + rng.nextDouble() * 6;
      amp += _peak(f, bladeHz, 34);          // 1/rev по лопастям
      amp += _peak(f, bladeHz * 2, 14);      // 2-я гармоника
      amp += _peak(f, shaftHz, 9);           // дисбаланс вала
      amp += _peak(f, bladeHz * 0.5, 6);     // субгармоника
      points.add(SpectrumPoint(f, amp));
    }

    _spectrum = points;
    _waveform = const [];
    _analysisKind = 'vibration';
    _verdict = bladeHz > 120
        ? 'Пик на ${bladeHz.toStringAsFixed(0)} Гц — в норме для винта '
            '${_prop.blades}×${_engine.label}.'
        : 'Основной пик ${bladeHz.toStringAsFixed(0)} Гц, амплитуда ниже порога.';
    _analyzing = false;
    notifyListeners();
  }

  /// «Поиск пропусков зажигания»: провалы в осциллограмме.
  Future<void> runMisfireDetection() async {
    _analyzing = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 600));

    final rng = _Lcg(7);
    final cylinders = _engine.cylinders;
    final samples = 240;
    final points = <SpectrumPoint>[];

    for (var i = 0; i < samples; i++) {
      final t = i / samples;
      final base = math.sin(t * math.pi * 2 * cylinders * 2) * 10;
      final noise = (rng.nextDouble() - 0.5) * 2.2;
      // Искусственный «пропуск» на 62% записи.
      final drop = (i > samples * 0.60 && i < samples * 0.66) ? -11.0 : 0.0;
      points.add(SpectrumPoint(i.toDouble(), base + noise + drop));
    }

    _waveform = points;
    _spectrum = const [];
    _analysisKind = 'misfire';
    _verdict = 'Обнаружен 1 провал амплитуды (${cylinders} цил., '
        '${_engine.label}). Требует проверки — демо-данные.';
    _analyzing = false;
    notifyListeners();
  }

  double _peak(double f, double center, double amplitude) {
    if (center <= 0) return 0;
    final sigma = center * 0.06 + 0.8;
    final d = (f - center) / sigma;
    return amplitude * math.exp(-0.5 * d * d);
  }
}

/// Детерминированный ГПСЧ: графики одинаковы между запусками.
class _Lcg {
  int _state;
  _Lcg(int seed) : _state = seed;
  double nextDouble() {
    _state = (_state * 1103515245 + 12345) & 0x7FFFFFFF;
    return _state / 0x7FFFFFFF;
  }
}
