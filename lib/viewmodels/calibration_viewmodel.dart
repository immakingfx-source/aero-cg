import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/aircraft_template.dart';
import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart';
import '../services/calibration_service.dart';

/// Какую из трёх точек калибруем.
enum StationTarget { left, right, third }

extension StationTargetX on StationTarget {
  String get label => switch (this) {
        StationTarget.left => 'Левая стойка',
        StationTarget.right => 'Правая стойка',
        StationTarget.third => 'Носовая / хвостовая стойка',
      };
}

/// MVVM: мастер калибровки для «неизвестных» бортов.
///
/// Шаги: размах → фото → опорный отрезок (2 тапа) → datum + стойка (2 тапа).
class CalibrationViewModel extends ChangeNotifier {
  final AircraftRepository _repo;

  CalibrationViewModel(this._repo);

  MyAircraft? _aircraft;
  MyAircraft? get aircraft => _aircraft;

  String? _photoPath;
  String? get photoPath => _photoPath;

  double _wingspan = 0;
  double get wingspan => _wingspan;

  Offset? _refA;
  Offset? _refB;
  Offset? get refA => _refA;
  Offset? get refB => _refB;

  Offset? _datumPoint;
  Offset? _gearPoint;
  Offset? get datumPoint => _datumPoint;
  Offset? get gearPoint => _gearPoint;

  StationTarget _target = StationTarget.left;
  StationTarget get target => _target;

  bool _busy = false;
  bool get busy => _busy;

  String? _message;
  String? get message => _message;

  void attachTo(MyAircraft aircraft) {
    _aircraft = aircraft;
    _wingspan = aircraft.left.arm <= 0 ? 0 : 0; // размах задаёт пользователь
    _message = null;
    notifyListeners();
  }

  void setWingspan(String raw) {
    _wingspan = double.tryParse(raw.replaceAll(',', '.').trim()) ?? 0;
    notifyListeners();
  }

  void setPhoto(String path) {
    _photoPath = path;
    _refA = null;
    _refB = null;
    _datumPoint = null;
    _gearPoint = null;
    _message = 'Отметьте опорный отрезок (размах) двумя тапами';
    notifyListeners();
  }

  void setTarget(StationTarget t) {
    _target = t;
    _gearPoint = null;
    notifyListeners();
  }

  /// Тап по фото: первые два — опора, затем datum, затем стойка.
  void tapAt(Offset point) {
    if (_refA == null) {
      _refA = point;
    } else if (_refB == null) {
      _refB = point;
    } else if (_datumPoint == null) {
      _datumPoint = point;
    } else {
      _gearPoint = point;
    }
    notifyListeners();
  }

  void resetTaps() {
    _refA = null;
    _refB = null;
    _datumPoint = null;
    _gearPoint = null;
    _message = null;
    notifyListeners();
  }

  bool get hasReference => _refA != null && _refB != null;
  bool get hasBothMarks => _datumPoint != null && _gearPoint != null;

  double? get referencePixels =>
      hasReference ? CalibrationService.pixelDistance(_refA!, _refB!) : null;

  double? get metersPerPixel => CalibrationService.metersPerPixel(
        referencePixels: referencePixels ?? 0,
        referenceMeters: _wingspan,
      );

  /// Итоговое плечо в мм от datum.
  double? get armMillimeters {
    final scale = metersPerPixel;
    if (scale == null || !hasBothMarks) return null;
    return CalibrationService.armMillimeters(
      datum: _datumPoint!,
      station: _gearPoint!,
      metersPerPixel: scale,
    );
  }

  double? get relativeErrorPercent => hasBothMarks
      ? CalibrationService.relativeErrorPercent(
          measuredPixels:
              CalibrationService.pixelDistance(_datumPoint!, _gearPoint!),
        )
      : null;

  bool get canSave =>
      _aircraft != null &&
      armMillimeters != null &&
      _wingspan > 0 &&
      _photoPath != null;

  /// Сохраняет рассчитанное плечо в выбранную точку борта.
  Future<bool> save() async {
    final ac = _aircraft;
    final arm = armMillimeters;
    if (ac == null || arm == null) {
      _message = 'Недостаточно данных: нужен размах, фото и 4 отметки';
      notifyListeners();
      return false;
    }

    _busy = true;
    notifyListeners();
    try {
      final updated = switch (_target) {
        StationTarget.left =>
          ac.copyWith(left: ac.left.copyWith(arm: arm)),
        StationTarget.right =>
          ac.copyWith(right: ac.right.copyWith(arm: arm)),
        StationTarget.third =>
          ac.copyWith(third: ac.third.copyWith(arm: arm)),
      }.copyWith(
        calibrated: true,
        armSource: 'Калибровка по фото (размах ${_wingspan.toStringAsFixed(2)} м)',
      );

      await _repo.upsert(updated);
      _aircraft = updated;
      _message = 'Плечо ${(arm / 1000).toStringAsFixed(3)} м сохранено';
      return true;
    } catch (e) {
      _message = 'Ошибка сохранения: $e';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Копия шаблона для отображения подсказок (размах по умолчанию).
  void prefillFromTemplate(AircraftTemplate? t) {
    if (t == null || _wingspan > 0) return;
    if (t.wingspan > 0) {
      _wingspan = t.wingspan;
      notifyListeners();
    }
  }
}
