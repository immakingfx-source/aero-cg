import 'aircraft_template.dart';

/// Конкретный борт пользователя (assets/data/my_aircrafts.json → копия в
/// каталоге приложения). Плечи хранятся в миллиметрах от datum.
class MyAircraft {
  final String id;
  final String templateId;
  final String registration;
  final String typeName;
  final String silhouettePlaceholder;

  final double mtow;
  final double emptyWeight;
  final double emptyArm;
  final String datumDescription;

  final double macLength;
  final double macLePosition;
  final List<EnvelopePoint> envelope;
  final double cgLimitForward;
  final double cgLimitAft;

  final StationSpec left;
  final StationSpec right;
  final StationSpec third;

  /// Заполняется мастером калибровки: откуда взяты плечи.
  final String armSource;
  final bool calibrated;
  final String createdAt;

  const MyAircraft({
    required this.id,
    required this.templateId,
    required this.registration,
    required this.typeName,
    required this.silhouettePlaceholder,
    required this.mtow,
    required this.emptyWeight,
    required this.emptyArm,
    required this.datumDescription,
    required this.macLength,
    required this.macLePosition,
    required this.envelope,
    required this.cgLimitForward,
    required this.cgLimitAft,
    required this.left,
    required this.right,
    required this.third,
    this.armSource = 'РЛЭ / формуляр',
    this.calibrated = false,
    required this.createdAt,
  });

  factory MyAircraft.fromTemplate(
    AircraftTemplate t,
    String registration, {
    String id = '',
    String createdAt = '',
  }) =>
      MyAircraft(
        id: id,
        templateId: t.id,
        registration: registration,
        typeName: t.name,
        silhouettePlaceholder: t.silhouettePlaceholder,
        mtow: t.mtow,
        emptyWeight: t.emptyWeight,
        emptyArm: t.emptyArm,
        datumDescription: t.datumDescription,
        macLength: t.macLength,
        macLePosition: t.macLePosition,
        envelope: t.envelope,
        cgLimitForward: t.cgLimitForward,
        cgLimitAft: t.cgLimitAft,
        left: t.left,
        right: t.right,
        third: t.third,
        createdAt: createdAt,
      );

  factory MyAircraft.fromJson(Map<String, dynamic> j) {
    final st = (j['stations'] as Map<String, dynamic>? ?? const {});
    return MyAircraft(
      id: j['id'] as String,
      templateId: (j['template_id'] as String?) ?? 'unknown',
      registration: (j['registration'] as String?) ?? '—',
      typeName: (j['type_name'] as String?) ?? 'Борт',
      silhouettePlaceholder: (j['silhouette_placeholder'] as String?) ?? '',
      mtow: (j['mtow'] as num?)?.toDouble() ?? 0,
      emptyWeight: (j['empty_weight'] as num?)?.toDouble() ?? 0,
      emptyArm: (j['empty_arm'] as num?)?.toDouble() ?? 0,
      datumDescription: (j['datum_description'] as String?) ?? '',
      macLength: (j['mac_length'] as num?)?.toDouble() ?? 1000,
      macLePosition: (j['mac_le_position'] as num?)?.toDouble() ?? 500,
      envelope: ((j['envelope'] as List<dynamic>?) ?? const [])
          .map((e) => EnvelopePoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      cgLimitForward: (j['cg_forward'] as num?)?.toDouble() ?? 0,
      cgLimitAft: (j['cg_aft'] as num?)?.toDouble() ?? 100,
      left: StationSpec.fromJson((st['left'] as Map<String, dynamic>?) ?? const {}),
      right:
          StationSpec.fromJson((st['right'] as Map<String, dynamic>?) ?? const {}),
      third: StationSpec.fromJson((st['third'] as Map<String, dynamic>?) ?? const {}),
      armSource: (j['arm_source'] as String?) ?? '',
      calibrated: (j['calibrated'] as bool?) ?? false,
      createdAt: (j['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'template_id': templateId,
        'registration': registration,
        'type_name': typeName,
        'silhouette_placeholder': silhouettePlaceholder,
        'mtow': mtow,
        'empty_weight': emptyWeight,
        'empty_arm': emptyArm,
        'datum_description': datumDescription,
        'mac_length': macLength,
        'mac_le_position': macLePosition,
        'envelope': envelope.map((e) => e.toJson()).toList(),
        'cg_forward': cgLimitForward,
        'cg_aft': cgLimitAft,
        'stations': {
          'left': left.toJson(),
          'right': right.toJson(),
          'third': third.toJson(),
        },
        'arm_source': armSource,
        'calibrated': calibrated,
        'created_at': createdAt,
      };

  MyAircraft copyWith({
    String? registration,
    double? mtow,
    double? emptyWeight,
    double? emptyArm,
    double? macLength,
    double? macLePosition,
    List<EnvelopePoint>? envelope,
    StationSpec? left,
    StationSpec? right,
    StationSpec? third,
    String? datumDescription,
    String? armSource,
    bool? calibrated,
    String? silhouettePlaceholder, // <-- ДОБАВЛЕНО
  }) =>
      MyAircraft(
        id: id,
        templateId: templateId,
        registration: registration ?? this.registration,
        typeName: typeName,
        silhouettePlaceholder: silhouettePlaceholder ?? this.silhouettePlaceholder, // <-- ДОБАВЛЕНО
        mtow: mtow ?? this.mtow,
        emptyWeight: emptyWeight ?? this.emptyWeight,
        emptyArm: emptyArm ?? this.emptyArm,
        datumDescription: datumDescription ?? this.datumDescription,
        macLength: macLength ?? this.macLength,
        macLePosition: macLePosition ?? this.macLePosition,
        envelope: envelope ?? this.envelope,
        cgLimitForward: cgLimitForward,
        cgLimitAft: cgLimitAft,
        left: left ?? this.left,
        right: right ?? this.right,
        third: third ?? this.third,
        armSource: armSource ?? this.armSource,
        calibrated: calibrated ?? this.calibrated,
        createdAt: createdAt,
      );
}