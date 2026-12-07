import 'package:flutter/foundation.dart';

import '../models/aircraft_template.dart';
import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart';

/// MVVM: главный экран — список бортов и база шаблонов.
class AircraftListViewModel extends ChangeNotifier {
  final AircraftRepository _repo;
  AircraftListViewModel([AircraftRepository? repo])
      : _repo = repo ?? AircraftRepository();

  List<MyAircraft> _aircrafts = const [];
  List<AircraftTemplate> _templates = const [];
  bool _loading = true;
  String? _error;

  List<MyAircraft> get aircrafts => _aircrafts;
  List<AircraftTemplate> get templates => _templates;
  bool get loading => _loading;
  String? get error => _error;
  bool get isEmpty => !_loading && _aircrafts.isEmpty;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.aircrafts(),
        _repo.templates(),
      ]);
      _aircrafts = results[0] as List<MyAircraft>;
      _templates = results[1] as List<AircraftTemplate>;
    } catch (e) {
      _error = 'Не удалось прочитать данные: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<MyAircraft?> addFromTemplate(
      AircraftTemplate template, String registration) async {
    try {
      final created = await _repo.addFromTemplate(
        template: template,
        registration: registration,
      );
      await load();
      return created;
    } catch (e) {
      _error = 'Не удалось добавить борт: $e';
      notifyListeners();
      return null;
    }
  }

  Future<MyAircraft?> addUnknown(String registration) async {
    try {
      final created = await _repo.addUnknown(registration);
      await load();
      return created;
    } catch (e) {
      _error = 'Не удалось добавить борт: $e';
      notifyListeners();
      return null;
    }
  }

  Future<void> remove(MyAircraft aircraft) async {
    await _repo.delete(aircraft.id);
    await load();
  }

  Future<void> refreshAircraft(MyAircraft updated) async {
    await _repo.upsert(updated);
    await load();
  }
}
