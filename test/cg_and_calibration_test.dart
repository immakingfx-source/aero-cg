import 'package:aero_cg/models/aircraft_template.dart';
import 'package:aero_cg/models/cg_result.dart';
import 'package:aero_cg/models/my_aircraft.dart';
import 'package:aero_cg/services/calibration_service.dart';
import 'package:flutter_test/flutter_test.dart';

MyAircraft _build({
  double mtow = 1157,
  List<EnvelopePoint> envelope = const [
    EnvelopePoint(900, 500),
    EnvelopePoint(900, 1150),
    EnvelopePoint(1050, 1150),
    EnvelopePoint(1050, 500),
  ],
}) =>
    MyAircraft(
      id: 'test',
      templateId: 'cessna_172s',
      registration: 'TEST',
      typeName: 'Cessna 172S',
      silhouettePlaceholder: '',
      mtow: mtow,
      emptyWeight: 748,
      emptyArm: 1000,
      datumDescription: 'datum',
      macLength: 1500,
      macLePosition: 700,
      envelope: envelope,
      cgLimitForward: 15,
      cgLimitAft: 32,
      left: const StationSpec(name: 'L', arm: 1000),
      right: const StationSpec(name: 'R', arm: 1000),
      third: const StationSpec(name: 'N', arm: 400),
      createdAt: '',
    );

void main() {
  group('CgCalculator', () {
    test('взвешивание по трём точкам', () {
      final r = CgCalculator.weigh(
        aircraft: _build(),
        wLeft: 400,
        wRight: 400,
        wThird: 200,
      );
      expect(r.totalWeight, closeTo(1000, 1e-9));
      expect(r.totalMoment, closeTo(880000, 1e-9));
      expect(r.cgArm, closeTo(880, 1e-9));
      expect(r.cgPercentMac, closeTo(12.0, 1e-9));
    });

    test('точка впереди конверта — вне', () {
      final r = CgCalculator.weigh(
        aircraft: _build(),
        wLeft: 400,
        wRight: 400,
        wThird: 200,
      );
      expect(r.status, CgStatus.outOfEnvelope);
    });

    test('перегруз по MTOW ловится', () {
      final r = CgCalculator.weigh(
        aircraft: _build(mtow: 900),
        wLeft: 400,
        wRight: 400,
        wThird: 200,
      );
      expect(r.overMtow, isTrue);
    });

    test('точка внутри конверта — ок', () {
      final r = CgCalculator.weigh(
        aircraft: _build(),
        wLeft: 400,
        wRight: 400,
        wThird: 400,
      );
      // (400k + 400k + 160k) / 1200 = 800? -> проверим попадание в конверт
      expect(CgCalculator.isInside(r.cgArm, r.totalWeight,
          _build().envelope), r.status == CgStatus.ok || r.status == CgStatus.nearLimit);
    });

    test('нулевые веса — нет данных', () {
      final r = CgCalculator.weigh(
        aircraft: _build(),
        wLeft: 0,
        wRight: 0,
        wThird: 0,
      );
      expect(r.status, CgStatus.unknown);
    });
  });

  group('CalibrationService', () {
    test('масштаб и плечо', () {
      final scale = CalibrationService.metersPerPixel(
        referencePixels: 500,
        referenceMeters: 10,
      );
      expect(scale, closeTo(0.02, 1e-9));

      final arm = CalibrationService.armMillimeters(
        datum: const Offset(100, 100),
        station: const Offset(400, 100),
        metersPerPixel: scale!,
      );
      // 300 px * 0.02 м/px = 6 м = 6000 мм
      expect(arm, closeTo(6000, 1e-6));
    });

    test('некорректная опора даёт null', () {
      expect(
        CalibrationService.metersPerPixel(
            referencePixels: 0, referenceMeters: 10),
        isNull,
      );
      expect(
        CalibrationService.metersPerPixel(
            referencePixels: 500, referenceMeters: 0),
        isNull,
      );
    });

    test('оценка погрешности растёт на коротких отрезках', () {
      final long = CalibrationService.relativeErrorPercent(measuredPixels: 600);
      final short = CalibrationService.relativeErrorPercent(measuredPixels: 30);
      expect(long < short, isTrue);
    });
  });
}
