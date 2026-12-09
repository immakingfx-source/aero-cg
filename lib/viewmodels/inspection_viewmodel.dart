import 'package:flutter/foundation.dart';

import '../models/inspection.dart';
import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart'; // <-- ДОБАВЛЕН ИМПОРТ
import '../services/inspection_repository.dart';
import '../services/pdf_service.dart';

/// MVVM: журнал замечаний + выгрузка PDF.
class InspectionViewModel extends ChangeNotifier {
  final InspectionRepository _repo;
  final PdfService _pdf;
  final AircraftRepository _aircraftRepo; // <-- ДОБАВЛЕНО

  InspectionViewModel(this.aircraft, {InspectionRepository? repo, PdfService? pdf, AircraftRepository? aircraftRepo})
      : _repo = repo ?? InspectionRepository(),
        _pdf = pdf ?? PdfService(),
        _aircraftRepo = aircraftRepo ?? AircraftRepository();

  final MyAircraft aircraft;

  List<Inspection> _items = const [];
  bool _loading = true;
  bool _submitting = false;
  bool _exporting = false;
  String? _error;

  List<Inspection> get items => _items;
  bool get loading => _loading;
  bool get submitting => _submitting;
  bool get exporting => _exporting;
  String? get error => _error;

  int get criticalCount =>
      _items.where((e) => e.severity == 'critical').length;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      _items = await _repo.listFor(aircraft.id);
      _error = null;
    } catch (e) {
      _error = 'Не удалось прочитать журнал: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> add({
    required String text,
    required List<String> photos,
    String severity = 'info',
  }) async {
    if (text.trim().isEmpty && photos.isEmpty) {
      _error = 'Добавьте текст или фото';
      notifyListeners();
      return false;
    }
    _submitting = true;
    notifyListeners();
    try {
      await _repo.add(
        aircraftId: aircraft.id,
        text: text,
        photoPaths: photos,
        severity: severity,
      );
      _items = await _repo.listFor(aircraft.id);
      _error = null;
      return true;
    } catch (e) {
      _error = 'Не удалось добавить запись: $e';
      return false;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  Future<void> remove(Inspection item) async {
    await _repo.delete(item.id);
    _items = await _repo.listFor(aircraft.id);
    notifyListeners();
  }

  /// Формирует PDF и открывает системный диалог «Поделиться».
  Future<void> exportPdf() async {
    _exporting = true;
    _error = null;
    notifyListeners();
    try {
      // Получаем веса перед генерацией PDF
      final weightsMap = await _aircraftRepo.getWeightsForReport(aircraft.id);
      final weightsList = weightsMap.values.toList();

      await _pdf.shareReport(
       aircraft: aircraft, 
       inspections: _items,
       weights: weightsList,
      );
    } catch (e) {
      _error = 'Не удалось сформировать PDF: $e';
    } finally {
      _exporting = false;
      notifyListeners();
    }
  }
    Future<bool> updateItem(Inspection item) async {
    _submitting = true;
    notifyListeners();
    try {
      await _repo.update(item);
      _items = await _repo.listFor(aircraft.id);
      _error = null;
      return true;
    } catch (e) {
      _error = 'Не удалось обновить: $e';
      return false;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }
}