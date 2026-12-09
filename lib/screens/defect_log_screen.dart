import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../models/inspection.dart';
import '../models/my_aircraft.dart';
import '../theme/app_theme.dart';
import '../viewmodels/inspection_viewmodel.dart';

/// Экран 4 — лог осмотра и замечаний с диктовкой, фото и выгрузкой PDF.
class DefectLogScreen extends StatelessWidget {
  final MyAircraft aircraft;

  const DefectLogScreen({super.key, required this.aircraft});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InspectionViewModel(aircraft)..load(),
      child: const _DefectLogView(),
    );
  }
}

class _DefectLogView extends StatelessWidget {
  const _DefectLogView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<InspectionViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Лог осмотра',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(vm.aircraft.registration,
                style: const TextStyle(
                    fontSize: 11, color: AppColors.silverDim)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Сформировать PDF',
            icon: vm.exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.picture_as_pdf_outlined),
            onPressed: vm.exporting ? null : () => _export(context, vm),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => ChangeNotifierProvider.value(
            value: vm,
            child: const _AddDefectSheet(), // Создание новой
          ),
        ),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('ЗАМЕЧАНИЕ',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Builder(
        builder: (context) {
          if (vm.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (vm.items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.fact_check_outlined,
                        size: 56, color: AppColors.silverDim),
                    SizedBox(height: 14),
                    Text('Замечаний пока нет',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text(
                      'Добавьте запись текстом, голосом или с фото.\n'
                      'Кнопка PDF соберёт отчёт для владельца.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 13,
                          color: AppColors.silverDim,
                          height: 1.4),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: vm.items.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              if (i == 0) return _SummaryBar(vm: vm);
              final item = vm.items[i - 1];
              return _InspectionCard(
                item: item,
                onDelete: () => vm.remove(item),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _export(BuildContext context, InspectionViewModel vm) async {
    await vm.exportPdf();
    if (!context.mounted) return;
    if (vm.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(vm.error!)));
    }
  }
}

class _SummaryBar extends StatelessWidget {
  final InspectionViewModel vm;
  const _SummaryBar({required this.vm});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.panelAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Text('${vm.items.length} записей',
              style: const TextStyle(fontSize: 13)),
          const Spacer(),
          if (vm.criticalCount > 0)
            Text('критичных: ${vm.criticalCount}',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.danger)),
        ],
      ),
    );
  }
}

class _InspectionCard extends StatelessWidget {
  final Inspection item;
  final VoidCallback onDelete;

  const _InspectionCard({required this.item, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final color = switch (item.severity) {
      'critical' => AppColors.danger,
      'warning' => AppColors.amber,
      _ => AppColors.silverDim,
    };
    final label = switch (item.severity) {
      'critical' => 'КРИТИЧНО',
      'warning' => 'ВНИМАНИЕ',
      _ => 'ИНФО',
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: color)),
              ),
              const SizedBox(width: 8),
              Text(_fmt(item.date),
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.silverDim)),
              const Spacer(),
              // Кнопка редактирования
              InkWell(
                onTap: () => _editNote(context),
                child: const Icon(Icons.edit, size: 18, color: AppColors.silverDim),
              ),
              const SizedBox(width: 12),
              // Кнопка удаления
              InkWell(
                onTap: onDelete,
                child: const Icon(Icons.close,
                    size: 18, color: AppColors.silverDim),
              ),
            ],
          ),
          if (item.text.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(item.text,
                style: const TextStyle(fontSize: 15, height: 1.35)),
          ],
          if (item.photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: item.photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(item.photos[i]),
                    width: 110,
                    height: 84,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 110,
                      color: AppColors.panelAlt,
                      child: const Icon(Icons.broken_image_outlined,
                          color: AppColors.silverDim, size: 20),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _editNote(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<InspectionViewModel>(),
        child: _AddDefectSheet(itemToEdit: item),
      ),
    );
  }

  static String _fmt(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
  }
}

/// Форма добавления и редактирования.
class _AddDefectSheet extends StatefulWidget {
  final Inspection? itemToEdit;
  const _AddDefectSheet({this.itemToEdit});

  @override
  State<_AddDefectSheet> createState() => _AddDefectSheetState();
}

class _AddDefectSheetState extends State<_AddDefectSheet> {
  final _textCtrl = TextEditingController();
  final _picker = ImagePicker();
  final _speech = stt.SpeechToText();

  final List<String> _photos = [];
  String _severity = 'info';
  bool _listening = false;
  bool _speechReady = false;
  String? _speechError;
  
  String _baseText = ''; // Для голосового ввода

  @override
  void initState() {
    super.initState();
    // Если редактируем, заполняем поля старыми данными
    if (widget.itemToEdit != null) {
      _textCtrl.text = widget.itemToEdit!.text;
      _photos.addAll(widget.itemToEdit!.photos);
      _severity = widget.itemToEdit!.severity;
    }
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _listening = false);
          }
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _speechError = 'Ошибка распознавания: ${error.errorMsg}';
          });
        },
      );
    } catch (e) {
      _speechReady = false;
      _speechError = 'Диктовка недоступна на этом устройстве';
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMic() async {
    if (!_speechReady) {
      setState(() => _speechError =
          'Распознавание речи недоступно. Проверьте разрешение микрофона.');
      return;
    }

    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }

    _baseText = _textCtrl.text.trim();

    setState(() {
      _listening = true;
      _speechError = null;
    });

    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: 'ru_RU',
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (result) {
        if (!mounted) return;
        final words = result.recognizedWords;
        final prefix = _baseText.isEmpty ? '' : '$_baseText ';
        _textCtrl.text = '$prefix$words';
        _textCtrl.selection =
            TextSelection.collapsed(offset: _textCtrl.text.length);
        setState(() {});
      },
    );
  }

  Future<void> _pickPhotos() async {
    try {
      final files = await _picker.pickMultiImage(
        maxWidth: 2000,
        imageQuality: 88,
      );
      if (files.isEmpty) return;
      setState(() => _photos.addAll(files.map((e) => e.path)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Не удалось получить фото: $e')));
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<InspectionViewModel>();
    final isEditing = widget.itemToEdit != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Text(isEditing ? 'Редактировать замечание' : 'Новое замечание',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final s in const [
                ('info', 'ИНФО', AppColors.silverDim),
                ('warning', 'ВНИМАНИЕ', AppColors.amber),
                ('critical', 'КРИТИЧНО', AppColors.danger),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      s.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _severity == s.$1 ? s.$3 : AppColors.silverDim,
                      ),
                    ),
                    selected: _severity == s.$1,
                    onSelected: (_) => setState(() => _severity = s.$1),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _textCtrl,
            maxLines: 4,
            minLines: 3,
            decoration: InputDecoration(
              hintText: 'Что обнаружено? Трещина, люфт, потёртость…',
              suffixIcon: IconButton(
                tooltip: _listening ? 'Остановить' : 'Диктовать',
                onPressed: _toggleMic,
                icon: Icon(
                  _listening ? Icons.mic : Icons.mic_none,
                  color: _listening ? AppColors.danger : AppColors.silver,
                ),
              ),
            ),
          ),
          if (_listening)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('● слушаю…',
                  style: TextStyle(fontSize: 12, color: AppColors.danger)),
            ),
          if (_speechError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_speechError!,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.amber, height: 1.3)),
            ),
          if (_photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(_photos[i]),
                          width: 100, height: 76, fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 2,
                      top: 2,
                      child: InkWell(
                        onTap: () => setState(() => _photos.removeAt(i)),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(2),
                          child: const Icon(Icons.close,
                              size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickPhotos,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 20),
                  label: const Text('ФОТО'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: vm.submitting ? null : _submit,
                  child: vm.submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(isEditing ? 'СОХРАНИТЬ' : 'ДОБАВИТЬ'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final vm = context.read<InspectionViewModel>();
    bool ok;

    if (widget.itemToEdit != null) {
      // РЕДАКТИРОВАНИЕ
      final updated = widget.itemToEdit!.copyWith(
        text: _textCtrl.text,
        photos: _photos,
        severity: _severity,
      );
      ok = await vm.updateItem(updated);
    } else {
      // СОЗДАНИЕ
      ok = await vm.add(
        text: _textCtrl.text,
        photos: _photos,
        severity: _severity,
      );
    }

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(vm.error ?? 'Ошибка')));
    }
  }
}