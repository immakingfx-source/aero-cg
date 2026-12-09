import 'dart:math' as math;

import '../models/aircraft_template.dart';
import '../models/my_aircraft.dart';
import 'json_store.dart';

/// Репозиторий бортов: шаблоны из aircraft_db.json + парк пользователя
/// в my_aircrafts.json.
class AircraftRepository {
  static const _dbFile = 'aircraft_db.json';
  static const _myFile = 'my_aircrafts.json';

  final JsonStore _store;
  AircraftRepository([JsonStore? store])
      : _store = store ?? JsonStore.instance;

  Future<List<AircraftTemplate>> templates() async {
    final data = await _store.read(_dbFile);
    final list = (data['templates'] as List<dynamic>?) ?? const [];
    return list
        .map((e) => AircraftTemplate.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AircraftTemplate?> templateById(String id) async {
    final all = await templates();
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<List<MyAircraft>> aircrafts() async {
    final data = await _store.read(_myFile);
    final list = (data['aircrafts'] as List<dynamic>?) ?? const [];
    final items = list
        .map((e) => MyAircraft.fromJson(e as Map<String, dynamic>))
        .toList();
    items.sort((a, b) => a.registration.compareTo(b.registration));
    return items;
  }

  Future<MyAircraft?> byId(String id) async {
    final all = await aircrafts();
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<MyAircraft> addFromTemplate({
    required AircraftTemplate template,
    required String registration,
  }) async {
    final now = DateTime.now().toIso8601String();
    final aircraft = MyAircraft.fromTemplate(
      template,
      registration.trim().isEmpty ? 'БЕЗ НОМЕРА' : registration.trim(),
      id: _newId(),
      createdAt: now,
    );
    await _upsert(aircraft);
    return aircraft;
  }

  /// «Неизвестный борт»: пустые плечи, всё задаётся вручную/калибровкой.
  Future<MyAircraft> addUnknown(String registration) async {
    final t = await templateById('unknown');
    final fallback = AircraftTemplate(
      id: 'unknown',
      name: 'Неизвестный борт',
      category: 'Мастер калибровки',
      mtow: 0,
      emptyWeight: 0,
      emptyArm: 0,
      datumDescription: 'Задаётся в мастере калибровки',
      macLength: 1000,
      macLePosition: 500,
      fuselageLength: 0,
      wingspan: 0,
      left: const StationSpec(name: 'Левая стойка', arm: 0),
      right: const StationSpec(name: 'Правая стойка', arm: 0),
      third: const StationSpec(name: 'Носовая стойка', arm: 0),
      envelope: const [],
      cgLimitForward: 0,
      cgLimitAft: 100,
      silhouettePlaceholder: 'Неизвестный борт',
      notes: '',
    );
    return addFromTemplate(
      template: t ?? fallback,
      registration: registration,
    );
  }

  Future<void> upsert(MyAircraft aircraft) => _upsert(aircraft);

  Future<void> _upsert(MyAircraft aircraft) async {
    final data = await _store.read(_myFile);
    final list = List<Map<String, dynamic>>.from(
      ((data['aircrafts'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final index = list.indexWhere((e) => e['id'] == aircraft.id);
    if (index >= 0) {
      list[index] = aircraft.toJson();
    } else {
      list.add(aircraft.toJson());
    }
    data['aircrafts'] = list;
    data['schema_version'] = 1;
    await _store.write(_myFile, data);
  }

  Future<void> delete(String id) async {
    final data = await _store.read(_myFile);
    final list = List<Map<String, dynamic>>.from(
      ((data['aircrafts'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    )..removeWhere((e) => e['id'] == id);
    data['aircrafts'] = list;
    await _store.write(_myFile, data);
  }

  /// Последнее сохранённое взвешивание — пишется в тот же JSON.
  Future<void> saveLastWeighing(
      String aircraftId, Map<String, dynamic> payload) async {
    final data = await _store.read(_myFile);
    final list = List<Map<String, dynamic>>.from(
      ((data['aircrafts'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final index = list.indexWhere((e) => e['id'] == aircraftId);
    if (index < 0) return;
    list[index]['last_weighing'] = payload;
    data['aircrafts'] = list;
    await _store.write(_myFile, data);
  }

  Future<Map<String, dynamic>?> lastWeighing(String aircraftId) async {
    final data = await _store.read(_myFile);
    final list = (data['aircrafts'] as List<dynamic>?) ?? const [];
    for (final e in list) {
      final map = Map<String, dynamic>.from(e as Map);
      if (map['id'] == aircraftId) {
        final lw = map['last_weighing'];
        return lw is Map ? Map<String, dynamic>.from(lw) : null;
      }
    }
    return null;
  }

  /// Сохраняет весовую сводку для отчета (без дублей).
  Future<void> saveWeightForReport(String aircraftId, String type, String summary) async {
    final data = await _store.read(_myFile);
    final list = List<Map<String, dynamic>>.from(
      ((data['aircrafts'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final index = list.indexWhere((e) => e['id'] == aircraftId);
    if (index >= 0) {
      final currentWeights = Map<String, String>.from(list[index]['report_weights'] ?? {});
      currentWeights[type] = summary; // Перезаписываем, если такой тип уже есть
      
      list[index]['report_weights'] = currentWeights;
      data['aircrafts'] = list;
      await _store.write(_myFile, data);
    }
  }

  /// Читает весовую сводку для отчета
  Future<Map<String, String>> getWeightsForReport(String aircraftId) async {
    final data = await _store.read(_myFile);
    final list = (data['aircrafts'] as List<dynamic>?) ?? const [];
    for (final e in list) {
      final map = Map<String, dynamic>.from(e as Map);
      if (map['id'] == aircraftId) {
        final raw = map['report_weights'];
        if (raw is Map) {
          return Map<String, String>.from(raw);
        }
        return {};
      }
    }
    return {};
  }

  static String _newId() {
    final rand = math.Random();
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final salt = rand.nextInt(1 << 20).toRadixString(36);
    return 'ac_${stamp}_$salt';
  }
}