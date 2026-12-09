import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../models/inspection.dart';
import 'json_store.dart';

/// Лог осмотра: хранение записей и копирование фото в каталог приложения.
class InspectionRepository {
  static const _file = 'inspections.json';

  final JsonStore _store;
  InspectionRepository([JsonStore? store])
      : _store = store ?? JsonStore.instance;

  Future<List<Inspection>> listFor(String aircraftId) async {
    final data = await _store.read(_file);
    final list = (data['inspections'] as List<dynamic>?) ?? const [];
    final items = list
        .map((e) => Inspection.fromJson(e as Map<String, dynamic>))
        .where((e) => e.aircraftId == aircraftId)
        .toList();
    items.sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  Future<Inspection> add({
    required String aircraftId,
    required String text,
    required List<String> photoPaths,
    String severity = 'info',
    String author = '',
  }) async {
    final id = _newId();
    final savedPhotos = <String>[];
    for (var i = 0; i < photoPaths.length; i++) {
      final saved = await _persistPhoto(photoPaths[i], id, i);
      if (saved != null) savedPhotos.add(saved);
    }

    final inspection = Inspection(
      id: id,
      aircraftId: aircraftId,
      createdAt: DateTime.now().toIso8601String(),
      text: text.trim(),
      photos: savedPhotos,
      severity: severity,
      author: author,
    );

    final data = await _store.read(_file);
    final list = List<Map<String, dynamic>>.from(
      ((data['inspections'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    )..add(inspection.toJson());
    data['inspections'] = list;
    data['schema_version'] = 1;
    await _store.write(_file, data);
    return inspection;
  }

  Future<void> delete(String id) async {
    final data = await _store.read(_file);
    final list = List<Map<String, dynamic>>.from(
      ((data['inspections'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    )..removeWhere((e) => e['id'] == id);
    data['inspections'] = list;
    await _store.write(_file, data);
  }
    Future<void> update(Inspection item) async {
    final data = await _store.read(_file);
    final list = List<Map<String, dynamic>>.from(
      ((data['inspections'] as List<dynamic>?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    );
    final index = list.indexWhere((e) => e['id'] == item.id);
    if (index >= 0) {
      list[index] = item.toJson();
      data['inspections'] = list;
      await _store.write(_file, data);
    }
  }

  /// image_picker отдаёт файл в кэше — копируем, иначе фото «испарится».
  Future<String?> _persistPhoto(String source, String inspectionId, int index) async {
    try {
      final src = File(source);
      if (!await src.exists()) return null;
      final dir = await _store.mediaDir('photos');
      final ext = p.extension(source).isEmpty ? '.jpg' : p.extension(source);
      final target = File(p.join(dir.path, '${inspectionId}_$index$ext'));
      await src.copy(target.path);
      return target.path;
    } catch (_) {
      return null;
    }
  }

  static String _newId() {
    final rand = math.Random();
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    return 'insp_${stamp}_${rand.nextInt(1 << 18).toRadixString(36)}';
  }
}
