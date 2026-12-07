import 'dart:math' as math;
import 'dart:ui';

/// Мастер калибровки: перевод пикселей фото в метры.
///
/// Логика: пользователь задаёт опорный отрезок на том же фото (размах крыла
/// в метрах) и отмечает его в пикселях. Отсюда масштаб «метров на пиксель»,
/// которым затем измеряется плечо Datum → стойка шасси.
///
/// ВАЖНО: опорный размер должен быть в ТОЙ ЖЕ плоскости снимка, что и
/// измеряемое плечо, иначе появляется перспективное искажение. Опорный
/// отрезок, снятый «в лоб» на боковом виде, даёт ошибку — сверяйте результат
/// с РЛЭ. TODO: заменить на гомографию по 4 точкам (перспективная коррекция).
class CalibrationService {
  const CalibrationService();

  /// Пиксельное расстояние между двумя точками.
  static double pixelDistance(Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Метров на пиксель. Возвращает null, если опора некорректна.
  static double? metersPerPixel({
    required double referencePixels,
    required double referenceMeters,
  }) {
    if (referencePixels <= 0 || referenceMeters <= 0) return null;
    return referenceMeters / referencePixels;
  }

  /// Плечо в миллиметрах от datum по двум точкам на фото.
  static double? armMillimeters({
    required Offset datum,
    required Offset station,
    required double metersPerPixel,
  }) {
    if (metersPerPixel <= 0) return null;
    final meters = pixelDistance(datum, station) * metersPerPixel;
    if (meters <= 0) return null;
    return meters * 1000.0;
  }

  /// Оценка погрешности: отношение опоры к измеряемому отрезку.
  /// Чем меньше отрезок, тем выше относительная ошибка тапа (±2–3 px).
  static double relativeErrorPercent({
    required double measuredPixels,
    double tapErrorPixels = 3.0,
  }) {
    if (measuredPixels <= 0) return 100.0;
    return (tapErrorPixels / measuredPixels) * 100.0;
  }
}
