import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/my_aircraft.dart';
import '../models/cg_result.dart';
import '../services/aircraft_repository.dart';

/// MVVM: состояние экрана взвешивания. Никакой UI-логики внутри.
class WeighingViewModel extends ChangeNotifier {
  final AircraftRepository _repo;
  final String aircraftId;

  WeighingViewModel(this._repo, this.aircraft) : aircraftId = aircraft.id;

  MyAircraft aircraft;

  double? _left;
  double? _right;
  double? _third;
  bool _saving = false;
  String? _error;
  DateTime? _savedAt;

  double? get left => _left;
  double? get right => _right;
  double? get third => _third;
  bool get saving => _saving;
  String? get error => _error;
  DateTime? get savedAt => _savedAt;

  bool get hasAllInputs =>
      (_left ?? 0) > 0 && (_right ?? 0) > 0 && (_third ?? 0) > 0;

  CgResult? get result {
    if (!hasAllInputs) return null;
    return CgCalculator.weigh(
      aircraft: aircraft,
      wLeft: _left!,
      wRight: _right!,
      wThird: _third!,
    );
  }

  /// Границы зелёной зоны на шкале, %САХ.
  ({double from, double to}) get percentRange {
    if (aircraft.cgLimitAft > aircraft.cgLimitForward) {
      return (from: aircraft.cgLimitForward, to: aircraft.cgLimitAft);
    }
    if (aircraft.envelope.length >= 3) {
      final arms = aircraft.envelope.map((e) => e.arm).toList()..sort();
      final from =
          (arms.first - aircraft.macLePosition) / aircraft.macLength * 100;
      final to = (arms.last - aircraft.macLePosition) / aircraft.macLength * 100;
      return (from: math.min(from, to), to: math.max(from, to));
    }
    return (from: 15, to: 30);
  }

  void setLeft(String raw) => _setValues(leftRaw: raw);
  void setRight(String raw) => _setValues(rightRaw: raw);
  void setThird(String raw) => _setValues(thirdRaw: raw);

  void _setValues({String? leftRaw, String? rightRaw, String? thirdRaw}) {
    double? parse(String? s) =>
        s == null ? null : double.tryParse(s.replaceAll(',', '.').trim());

    if (leftRaw != null) _left = parse(leftRaw);
    if (rightRaw != null) _right = parse(rightRaw);
    if (thirdRaw != null) _third = parse(thirdRaw);
    _error = null;
    notifyListeners();
  }

  void clear() {
    _left = null;
    _right = null;
    _third = null;
    _error = null;
    notifyListeners();
  }

  /// «Рассчитать» + сохранение последнего результата в my_aircrafts.json.
  Future<bool> calculateAndSave() async {
    final r = result;
    if (r == null) {
      _error = 'Введите все три веса';
      notifyListeners();
      return false;
    }

    _saving = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      await _repo.saveLastWeighing(aircraftId, {
        'timestamp': now.toIso8601String(),
        'left': _left,
        'right': _right,
        'third': _third,
        'total_weight': r.totalWeight,
        'cg_arm': r.cgArm,
        'cg_percent_mac': r.cgPercentMac,
        'status': r.status.name,
      });
      _savedAt = now;
      return true;
    } catch (e) {
      _error = 'Не удалось сохранить: $e';
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  /// Записать текущие показания как новый пустой вес борта.
  Future<void> setAsEmptyWeight() async {
    final r = result;
    if (r == null) return;
    aircraft = aircraft.copyWith(
      emptyWeight: r.totalWeight,
      emptyArm: r.cgArm,
    );
    await _repo.upsert(aircraft);
    notifyListeners();
  }
}
