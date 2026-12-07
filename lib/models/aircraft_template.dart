/// Точка конверта центровки: [arm] и [weight] в единицах борта (мм, кг).
class EnvelopePoint {
  final double arm;
  final double weight;

  const EnvelopePoint(this.arm, this.weight);

  factory EnvelopePoint.fromJson(Map<String, dynamic> j) => EnvelopePoint(
        (j['arm'] as num?)?.toDouble() ?? 0.0,
        (j['weight'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toJson() => {'arm': arm, 'weight': weight};
}

/// Описание одной точки взвешивания (стойка / скула / хвостовая точка).
class StationSpec {
  final String name;
  final double arm;

  const StationSpec({required this.name, required this.arm});

  factory StationSpec.fromJson(Map<String, dynamic> j) => StationSpec(
        name: (j['name'] as String?) ?? 'Стойка',
        arm: (j['arm'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {'name': name, 'arm': arm};

  StationSpec copyWith({String? name, double? arm}) =>
      StationSpec(name: name ?? this.name, arm: arm ?? this.arm);
}

/// Шаблон самолёта из assets/data/aircraft_db.json.
class AircraftTemplate {
  final String id;
  final String name;
  final String category;
  final double mtow;
  final double emptyWeight;
  final double emptyArm;
  final String datumDescription;
  final double macLength;
  final double macLePosition;
  final double fuselageLength;
  final double wingspan;
  final StationSpec left;
  final StationSpec right;
  final StationSpec third;
  final List<EnvelopePoint> envelope;
  final double cgLimitForward;
  final double cgLimitAft;
  final String silhouettePlaceholder;
  final String notes;

  const AircraftTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.mtow,
    required this.emptyWeight,
    required this.emptyArm,
    required this.datumDescription,
    required this.macLength,
    required this.macLePosition,
    required this.fuselageLength,
    required this.wingspan,
    required this.left,
    required this.right,
    required this.third,
    required this.envelope,
    required this.cgLimitForward,
    required this.cgLimitAft,
    required this.silhouettePlaceholder,
    required this.notes,
  });

  factory AircraftTemplate.fromJson(Map<String, dynamic> j) {
    final stations = (j['stations'] as Map<String, dynamic>? ?? const {});
    final limits =
        (j['cg_limits_percent_mac'] as Map<String, dynamic>? ?? const {});
    return AircraftTemplate(
      id: (j['id'] as String?) ?? 'unknown',
      name: (j['name'] as String?) ?? 'Без названия',
      category: (j['category'] as String?) ?? '',
      mtow: (j['mtow'] as num?)?.toDouble() ?? 0,
      emptyWeight: (j['empty_weight'] as num?)?.toDouble() ?? 0,
      emptyArm: (j['empty_arm'] as num?)?.toDouble() ?? 0,
      datumDescription: (j['datum_description'] as String?) ?? '',
      macLength: (j['mac_length'] as num?)?.toDouble() ?? 0,
      macLePosition: (j['mac_le_position'] as num?)?.toDouble() ?? 0,
      fuselageLength: (j['fuselage_length'] as num?)?.toDouble() ?? 0,
      wingspan: (j['wingspan'] as num?)?.toDouble() ?? 0,
      left: StationSpec.fromJson(
          (stations['left'] as Map<String, dynamic>?) ?? const {}),
      right: StationSpec.fromJson(
          (stations['right'] as Map<String, dynamic>?) ?? const {}),
      third: StationSpec.fromJson(
          (stations['third'] as Map<String, dynamic>?) ?? const {}),
      envelope: ((j['envelope'] as List<dynamic>?) ?? const [])
          .map((e) => EnvelopePoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      cgLimitForward: (limits['forward'] as num?)?.toDouble() ?? 0,
      cgLimitAft: (limits['aft'] as num?)?.toDouble() ?? 100,
      silhouettePlaceholder:
          (j['silhouette_placeholder'] as String?) ??
              (j['name'] as String? ?? 'Силуэт'),
      notes: (j['notes'] as String?) ?? '',
    );
  }
}