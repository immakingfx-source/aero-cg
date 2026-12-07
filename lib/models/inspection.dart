/// Запись лога осмотра (assets/data/inspections.json).
class Inspection {
  final String id;
  final String aircraftId;   // регистрация или id борта
  final String createdAt;    // ISO-8601
  final String text;
  final List<String> photos; // абсолютные пути к файлам
  final String severity;     // 'info' | 'warning' | 'critical'
  final String author;

  const Inspection({
    required this.id,
    required this.aircraftId,
    required this.createdAt,
    required this.text,
    this.photos = const [],
    this.severity = 'info',
    this.author = '',
  });

  factory Inspection.fromJson(Map<String, dynamic> j) => Inspection(
        id: j['id'] as String,
        aircraftId: (j['aircraft_id'] as String?) ?? '',
        createdAt: (j['created_at'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        photos: ((j['photos'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        severity: (j['severity'] as String?) ?? 'info',
        author: (j['author'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'aircraft_id': aircraftId,
        'created_at': createdAt,
        'text': text,
        'photos': photos,
        'severity': severity,
        'author': author,
      };

  Inspection copyWith({String? text, List<String>? photos, String? severity}) =>
      Inspection(
        id: id,
        aircraftId: aircraftId,
        createdAt: createdAt,
        text: text ?? this.text,
        photos: photos ?? this.photos,
        severity: severity ?? this.severity,
        author: author,
      );

  DateTime get date =>
      DateTime.tryParse(createdAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
}
