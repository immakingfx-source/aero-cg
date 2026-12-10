import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/inspection.dart';
import '../models/my_aircraft.dart';
import '../models/weight_summary.dart';

/// Сборка PDF-отчёта по осмотру и системный диалог «Поделиться».
class PdfService {
  static const _fontAsset = 'assets/fonts/DejaVuSans.ttf';

  pw.Font? _font;

  Future<pw.Font> _loadFont() async {
    _font ??= pw.Font.ttf(await rootBundle.load(_fontAsset));
    return _font!;
  }

  /// Строит PDF. Принимает весовую сводку [weights]:
  /// {тип взвешивания: 'Вес: … кг, ЦТ: … % САХ.'}.
  Future<Uint8List> buildReport({
    required MyAircraft aircraft,
    required List<Inspection> inspections,
    required Map<String, String> weights,
    String engineer = 'Авиаинженер',
  }) async {
    final font = await _loadFont();
    final doc = pw.Document();
    final theme = pw.ThemeData.withFont(base: font, bold: font);
    final images = await _loadPhotos(inspections);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        theme: theme,
        header: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(bottom: 12),
          child: pw.Text(
            'Aero CG · Лог осмотра',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerLeft,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'Стр. ${context.pageNumber} / ${context.pagesCount}. '
            'Документ сформирован приложением; не заменяет запись в формуляре.',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
        build: (context) {
          // Строки сводки берём из общего форматтера: то же самое
          // видит инженер в шапке на экране осмотра.
          final weightLines = formatWeightSummary(weights);
          return [
            _header(aircraft),
            pw.SizedBox(height: 14),

            // === БЛОК ВЕСОВОЙ СВОДКИ ===
            if (weightLines.isNotEmpty) ...[
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'ВЕСОВАЯ СВОДКА',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    ...weightLines.map(
                      (w) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2),
                        child: pw.Text(
                          '• $w',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
            ],

            _summary(inspections),
            pw.SizedBox(height: 16),
            if (inspections.isEmpty)
              pw.Text('Замечаний нет.', style: const pw.TextStyle(fontSize: 11))
            else
              ...inspections.asMap().entries.map(
                (e) => _defectCard(e.value, images[e.value.id] ?? const []),
              ),
          ];
        },
      ),
    );

    return doc.save();
  }

  Future<void> shareReport({
    required MyAircraft aircraft,
    required List<Inspection> inspections,
    required Map<String, String> weights,
    String engineer = 'Авиаинженер',
  }) async {
    final bytes = await buildReport(
      aircraft: aircraft,
      inspections: inspections,
      weights: weights,
      engineer: engineer,
    );
    final safeReg = aircraft.registration.replaceAll(RegExp(r'[^\w\-]+'), '_');
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'inspection_${safeReg}_${_stamp(DateTime.now())}.pdf',
    );
  }

  pw.Widget _header(MyAircraft ac) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        'ОТЧЁТ ОБ ОСМОТРЕ',
        style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 6),
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _kv('Борт', ac.registration),
                _kv('Тип', ac.typeName),
                _kv('Плечи', ac.armSource),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _kv('Дата', _stamp(DateTime.now())), // Дата осталась
                _kv('MTOW', '${ac.mtow.toStringAsFixed(0)} кг'),
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Divider(color: PdfColors.grey400, thickness: 0.6),
    ],
  );

  pw.Widget _summary(List<Inspection> items) {
    final critical = items.where((e) => e.severity == 'critical').length;
    final warning = items.where((e) => e.severity == 'warning').length;
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey200,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Всего замечаний: ${items.length}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            'Критичных: $critical',
            style: pw.TextStyle(fontSize: 10, color: PdfColors.red800),
          ),
          pw.Text(
            'Внимание: $warning',
            style: pw.TextStyle(fontSize: 10, color: PdfColors.orange800),
          ),
        ],
      ),
    );
  }

  pw.Widget _defectCard(Inspection item, List<pw.ImageProvider> images) {
    final color = switch (item.severity) {
      'critical' => PdfColors.red700,
      'warning' => PdfColors.orange700,
      _ => PdfColors.grey700,
    };
    final label = switch (item.severity) {
      'critical' => 'КРИТИЧНО',
      'warning' => 'ВНИМАНИЕ',
      _ => 'ИНФО',
    };

    // Берем только первую картинку (если есть), чтобы не ломать верстку
    pw.ImageProvider? mainImage;
    if (images.isNotEmpty) {
      mainImage = images.first;
    }

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Шапка с бейджем и датой
          pw.Row(
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  color: color,
                  borderRadius: pw.BorderRadius.circular(3),
                ),
                child: pw.Text(
                  label,
                  style: pw.TextStyle(fontSize: 7, color: PdfColors.white),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                _stamp(item.date),
                style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
              ),
            ],
          ),
          pw.SizedBox(height: 8),

          // Основная строка: Картинка | Текст | Чекбокс
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. Левая колонка: Картинка (или пусто)
              if (mainImage != null) ...[
                pw.Container(
                  width: 180,
                  height: 140,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                  ),
                  child: pw.Image(mainImage, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(width: 10),
              ] else ...[
                pw.SizedBox(width: 10), // Пустое место для выравнивания
              ],

              // 2. Центральная колонка: Текст
              pw.Expanded(
                child: pw.Text(
                  item.text,
                  style: const pw.TextStyle(fontSize: 11),
                ),
              ),
              pw.SizedBox(width: 10),

              // 3. Правая колонка: Чекбокс
              pw.Column(
                children: [
                  pw.Container(
                    width: 12,
                    height: 12,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.black, width: 1),
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Испр.',
                    style: pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _kv(String key, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Text('$key: $value', style: const pw.TextStyle(fontSize: 10)),
  );

  Future<Map<String, List<pw.ImageProvider>>> _loadPhotos(
    List<Inspection> items,
  ) async {
    final result = <String, List<pw.ImageProvider>>{};
    for (final item in items) {
      final list = <pw.ImageProvider>[];
      for (final path in item.photos) {
        try {
          final file = File(path);
          if (!await file.exists()) continue;
          list.add(pw.MemoryImage(await file.readAsBytes()));
        } catch (_) {
          // Битое фото не должно ломать отчёт.
        }
      }
      result[item.id] = list;
    }
    return result;
  }

  static String _stamp(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
  }
}
