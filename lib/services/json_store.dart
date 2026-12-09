import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Файловое «хранилище» вместо SQL.
///
/// assets/data/*.json — это seed-данные (только чтение из бандла).
/// При первом запуске они копируются в каталог приложения, и дальше
/// приложение читает/пишет ТОЛЬКО копии. Иначе запись в assets невозможна.
class JsonStore {
  JsonStore._();
  static final JsonStore instance = JsonStore._();

  static const _seedFiles = <String>[
    'aircraft_db.json',
    'my_aircrafts.json',
    'inspections.json',
  ];

  Directory? _dir;
  Future<void>? _initFuture;

  /// Каталог с рабочими копиями JSON.
  Future<Directory> get directory async {
    await ensureInitialized();
    return _dir!;
  }

  Future<void> ensureInitialized() {
    _initFuture ??= _bootstrap();
    return _initFuture!;
  }

  Future<void> _bootstrap() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'aero_cg'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _dir = dir;

    for (final name in _seedFiles) {
      final target = File(p.join(dir.path, name));
      if (await target.exists()) continue;
      try {
        final raw = await rootBundle.loadString('assets/data/$name');
        await target.writeAsString(raw, flush: true);
      } catch (_) {
        // Файл отсутствует в бандле — создаём пустую заготовку.
        await target.writeAsString(
          jsonEncode(<String, dynamic>{'schema_version': 1}),
          flush: true,
        );
      }
    }
  }

  Future<Map<String, dynamic>> read(String fileName) async {
    final dir = await directory;
    final file = File(p.join(dir.path, fileName));
    if (!await file.exists()) return <String, dynamic>{'schema_version': 1};
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return <String, dynamic>{'schema_version': 1};
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// Атомарная запись: сначала пишем в .tmp, потом переименовываем.
  Future<void> write(String fileName, Map<String, dynamic> data) async {
    final dir = await directory;
    final file = File(p.join(dir.path, fileName));
    final tmp = File('${file.path}.tmp');
    const encoder = JsonEncoder.withIndent('  ');
    
    // 1. Пишем данные во временный файл
    await tmp.writeAsString(encoder.convert(data), flush: true);
    
    // 2. Атомарно переименовываем tmp в основной файл
    // Это защищает от потери данных, если телефон выключится в момент записи.
    await tmp.rename(file.path);
  }

  /// Каталог для пользовательских фото и PDF.
  Future<Directory> mediaDir(String sub) async {
    final dir = await directory;
    final target = Directory(p.join(dir.path, sub));
    if (!await target.exists()) await target.create(recursive: true);
    return target;
  }
}