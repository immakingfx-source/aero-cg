/// Подписи типов взвешивания и форматирование весовой сводки.
///
/// Один источник правды: и шапка на экране осмотра, и PDF-отчёт берут
/// строки отсюда, поэтому предпросмотр не расходится с документом.
library;

/// Ключ записи в `report_weights` → человекочитаемый тип.
const Map<String, String> weightTypeLabels = {
  'empty': 'Пустой',
  'ramp': 'Заправленный',
  'takeoff': 'С экипажем',
  'max': 'Максимальный',
};

String weightTypeLabel(String type) => weightTypeLabels[type] ?? 'Вес';

/// Порядок вывода: от пустого к максимальному, чтобы сводка читалась.
const List<String> _weightOrder = ['empty', 'ramp', 'takeoff', 'max'];

/// Превращает `{тип: строка сводки}` в список строк вида
/// «Пустой — Вес: 1157.0 кг, ЦТ: 28.4% САХ.».
///
/// Неизвестные типы уходят в конец, а не теряются: если появится новый
/// тип взвешивания, он всё равно попадёт в отчёт.
List<String> formatWeightSummary(Map<String, String> weights) {
  final known = <String>[];
  final unknown = <String>[];

  for (final type in _weightOrder) {
    final summary = weights[type];
    if (summary != null && summary.trim().isNotEmpty) {
      known.add('${weightTypeLabel(type)} — $summary');
    }
  }
  for (final entry in weights.entries) {
    if (_weightOrder.contains(entry.key)) continue;
    if (entry.value.trim().isEmpty) continue;
    unknown.add('${weightTypeLabel(entry.key)} — ${entry.value}');
  }

  return [...known, ...unknown];
}
