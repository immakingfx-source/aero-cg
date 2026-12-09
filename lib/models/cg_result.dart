import 'dart:math' as math;

import 'aircraft_template.dart';
import 'my_aircraft.dart';

enum CgStatus { ok, nearLimit, outOfEnvelope, unknown }

extension CgStatusX on CgStatus {
  bool get isOk => this == CgStatus.ok;
  String get label => switch (this) {
        CgStatus.ok => 'В ДОПУСКЕ',
        CgStatus.nearLimit => 'ПО ГРАНИЦЕ',
        CgStatus.outOfEnvelope => 'ВНЕ ДОПУСКА',
        CgStatus.unknown => 'НЕТ ДАННЫХ',
      };
}

/// Результат расчёта центровки. Единицы: кг и мм от datum.
class CgResult {
  final double totalWeight;
  final double totalMoment;
  final double cgArm;
  final double cgPercentMac;
  final CgStatus status;
  final bool overMtow;

  const CgResult({
    required this.totalWeight,
    required this.totalMoment,
    required this.cgArm,
    required this.cgPercentMac,
    required this.status,
    required this.overMtow,
  });

  static const empty = CgResult(
    totalWeight: 0,
    totalMoment: 0,
    cgArm: 0,
    cgPercentMac: 0,
    status: CgStatus.unknown,
    overMtow: false,
  );
}

/// Чистая математика центровки, без Flutter и без I/O.
class CgCalculator {
  /// Расчёт по трём точкам взвешивания.
  static CgResult weigh({
    required MyAircraft aircraft,
    required double wLeft,
    required double wRight,
    required double wThird,
  }) {
    final weights = [wLeft, wRight, wThird];
    final arms = [
      aircraft.left.arm,
      aircraft.right.arm,
      aircraft.third.arm,
    ];
    return fromLoads(
      aircraft: aircraft,
      weights: weights,
      arms: arms,
    );
  }

  /// Общий случай: произвольный набор грузов с плечами.
  static CgResult fromLoads({
    required MyAircraft aircraft,
    required List<double> weights,
    required List<double> arms,
  }) {
    assert(weights.length == arms.length);

    var total = 0.0;
    var moment = 0.0;
    for (var i = 0; i < weights.length; i++) {
      total += weights[i];
      moment += weights[i] * arms[i];
    }

    if (total <= 0 || aircraft.macLength <= 0) {
      return CgResult.empty;
    }

    final arm = moment / total;
    final pct = (arm - aircraft.macLePosition) / aircraft.macLength * 100;

    return CgResult(
      totalWeight: total,
      totalMoment: moment,
      cgArm: arm,
      cgPercentMac: pct,
      status: classify(arm, total, aircraft),
      overMtow: aircraft.mtow > 0 && total > aircraft.mtow,
    );
  }

  /// Точка внутри многоугольника конверта (ray casting).
  static bool isInside(
      double arm, double weight, List<EnvelopePoint> envelope) {
    if (envelope.length < 3) return false;
    var inside = false;
    for (var i = 0, j = envelope.length - 1; i < envelope.length; j = i++) {
      final xi = envelope[i].arm, yi = envelope[i].weight;
      final xj = envelope[j].arm, yj = envelope[j].weight;
      final crosses = ((yi > weight) != (yj > weight)) &&
          (arm < (xj - xi) * (weight - yi) / (yj - yi) + xi);
      if (crosses) inside = !inside;
    }
    return inside;
  }

  static double _distanceToEdge(
      double arm, double weight, List<EnvelopePoint> envelope) {
    if (envelope.length < 2) return double.infinity;
    var best = double.infinity;
    for (var i = 0; i < envelope.length; i++) {
      final a = envelope[i];
      final b = envelope[(i + 1) % envelope.length];
      best = math.min(best, _segmentDistance(arm, weight, a, b));
    }
    return best;
  }

  static double _segmentDistance(
      double px, double py, EnvelopePoint a, EnvelopePoint b) {
    final dx = b.arm - a.arm, dy = b.weight - a.weight;
    final len2 = dx * dx + dy * dy;
    if (len2 == 0) {
      return math.sqrt(math.pow(px - a.arm, 2) + math.pow(py - a.weight, 2));
    }
    var t = ((px - a.arm) * dx + (py - a.weight) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final cx = a.arm + t * dx, cy = a.weight + t * dy;
    return math.sqrt(math.pow(px - cx, 2) + math.pow(py - cy, 2));
  }

  /// Классификация точки: конверт (если задан) + границы %САХ.
  static CgStatus classify(double arm, double weight, MyAircraft ac) {
    final hasEnvelope = ac.envelope.length >= 3;
    final hasLimits = ac.macLength > 0 && ac.cgLimitAft > ac.cgLimitForward;

        if (hasEnvelope) {
      if (!isInside(arm, weight, ac.envelope)) return CgStatus.outOfEnvelope;
      
      final d = _distanceToEdge(arm, weight, ac.envelope);
      
      // Считаем ширину конверта
      final xs = ac.envelope.map((e) => e.arm).toList();
      final maxX = xs.reduce((a, b) => a > b ? a : b);
      final minX = xs.reduce((a, b) => a < b ? a : b);
      final width = maxX - minX;
      
      // Порог 5% от ширины конверта
      final threshold = width * 0.05; 
      
      return d < threshold ? CgStatus.nearLimit : CgStatus.ok;
    }

    if (hasLimits) {
      final pct = (arm - ac.macLePosition) / ac.macLength * 100;
      if (pct < ac.cgLimitForward || pct > ac.cgLimitAft) {
        return CgStatus.outOfEnvelope;
      }
      final margin = math.min(
        (pct - ac.cgLimitForward).abs(),
        (ac.cgLimitAft - pct).abs(),
      );
      return margin < 1.5 ? CgStatus.nearLimit : CgStatus.ok;
    }

    return CgStatus.unknown;
  }
}
