import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/aircraft_template.dart';
import '../models/my_aircraft.dart';
import '../theme/app_theme.dart';
import '../viewmodels/aircraft_list_viewmodel.dart';
import '../widgets/silhouette_placeholder.dart';
import 'aircraft_detail_screen.dart';

/// Экран 1 — главное меню: сохранённые борта + добавление.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AircraftListViewModel>().load();
    });
  }

  Future<void> _openAddSheet() async {
    final vm = context.read<AircraftListViewModel>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.panel,
      builder: (_) => _AddAircraftSheet(vm: vm),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AircraftListViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('AERO CG'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            icon: const Icon(Icons.refresh),
            onPressed: vm.load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add),
        label: const Text('ДОБАВИТЬ БОРТ',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
      ),
      body: Builder(
        builder: (context) {
          if (vm.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (vm.error != null) {
            return _Message(
              icon: Icons.error_outline,
              title: 'Ошибка чтения данных',
              subtitle: vm.error!,
              action: ('Повторить', vm.load),
            );
          }
          if (vm.isEmpty) {
            return _Message(
              icon: Icons.flight_takeoff,
              title: 'Парк пуст',
              subtitle:
                  'Добавьте борт из базы шаблонов или создайте «Неизвестный борт» '
                  'и откалибруйте его вручную.',
              action: ('Добавить борт', _openAddSheet),
            );
          }

          return RefreshIndicator(
            onRefresh: vm.load,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: vm.aircrafts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _AircraftTile(
                aircraft: vm.aircrafts[i],
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        AircraftDetailScreen(aircraftId: vm.aircrafts[i].id),
                  ),
                ),
                onDelete: () => vm.remove(vm.aircrafts[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AircraftTile extends StatelessWidget {
  final MyAircraft aircraft;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _AircraftTile({
    required this.aircraft,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: aircraft.calibrated
                  ? AppColors.amber.withValues(alpha: 0.5)
                  : AppColors.line,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 92,
                child: SilhouettePlaceholder(
                  templateId: aircraft.templateId, // ИСПРАВЛЕНО: передаем ID для картинки
                  height: 72,
                  compact: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      aircraft.registration,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      aircraft.typeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.silverDim),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _badge(
                          'MTOW ${aircraft.mtow.toStringAsFixed(0)} кг',
                          AppColors.silverDim,
                        ),
                        const SizedBox(width: 6),
                        if (aircraft.calibrated)
                          _badge('КАЛИБРОВАН', AppColors.amber),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Удалить',
                icon: const Icon(Icons.delete_outline,
                    color: AppColors.silverDim),
                onPressed: () => _confirmDelete(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 10,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
                color: color)),
      );

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Удалить борт?'),
        content: Text(
            '${aircraft.registration} будет удалён из парка. Записи осмотра '
            'останутся в журнале.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true) onDelete();
  }
}

/// Шторка добавления борта: из базы шаблонов или «Неизвестный борт».
class _AddAircraftSheet extends StatefulWidget {
  final AircraftListViewModel vm;
  const _AddAircraftSheet({required this.vm});

  @override
  State<_AddAircraftSheet> createState() => _AddAircraftSheetState();
}

class _AddAircraftSheetState extends State<_AddAircraftSheet> {
  final _regCtrl = TextEditingController();
  AircraftTemplate? _selected;

  @override
  void dispose() {
    _regCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Фильтруем список от 'unknown', чтобы не было дубля с кнопкой
    final templates = widget.vm.templates.where((t) => t.id != 'unknown').toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2)),
          ),
          const Text('Новый борт',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Выберите тип из базы или создайте «неизвестный»',
              style: TextStyle(fontSize: 13, color: AppColors.silverDim)),
          const SizedBox(height: 12),

          // Кнопка «Неизвестный борт» наверху
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.amber.withValues(alpha: 0.7)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_circle_outline, color: AppColors.amber),
              label: const Text(
                'СОЗДАТЬ НЕИЗВЕСТНЫЙ БОРТ (РУЧНОЙ ВВОД)',
                style: TextStyle(
                  color: AppColors.amber,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              onPressed: () {
                final unknownT = AircraftTemplate(
                  id: 'unknown',
                  name: 'Неизвестный борт',
                  category: 'Ручной ввод',
                  mtow: 0,
                  emptyWeight: 0,
                  emptyArm: 0,
                  datumDescription: 'Задаётся вручную',
                  macLength: 0,
                  macLePosition: 0,
                  fuselageLength: 0,
                  wingspan: 0,
                  left: const StationSpec(name: 'Левая', arm: 0),
                  right: const StationSpec(name: 'Правая', arm: 0),
                  third: const StationSpec(name: 'Нос', arm: 0),
                  envelope: const [],
                  cgLimitForward: 0,
                  cgLimitAft: 100,
                  silhouettePlaceholder: 'Неизвестный борт',
                  notes: '',
                );
                setState(() => _selected = unknownT);
              },
            ),
          ),
          
          const SizedBox(height: 16),
          const Text('Или выберите из базы:',
              style: TextStyle(fontSize: 12, color: AppColors.silverDim)),
          const SizedBox(height: 8),

          // Основной список
          SizedBox(
            height: 210,
            child: ListView.separated(
              itemCount: templates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final t = templates[i];
                final selected = _selected?.id == t.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selected = t),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.neon.withValues(alpha: 0.08)
                          : AppColors.panelAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: selected ? AppColors.neon : AppColors.line),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.airplanemode_active,
                          color: selected ? AppColors.neon : AppColors.silverDim,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.name,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                'MTOW ${t.mtow.toStringAsFixed(0)} кг · ${t.category}',
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.silverDim),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          const Icon(Icons.check_circle,
                              color: AppColors.neon, size: 20),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _regCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Регистрационный номер',
              hintText: 'RA-1234G',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _selected == null ? null : _submit,
            child: const Text('СОЗДАТЬ БОРТ'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final t = _selected!;
    final reg = _regCtrl.text.trim();
    if (reg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Укажите регистрационный номер')),
      );
      return;
    }

    final created = t.id == 'unknown'
        ? await widget.vm.addUnknown(reg)
        : await widget.vm.addFromTemplate(t, reg);

    if (!mounted || created == null) return;
    Navigator.of(context).pop();
    if (t.id == 'unknown') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Борт создан. Откройте карточку → «Калибровка».'),
        ),
      );
    }
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final (String, VoidCallback)? action;

  const _Message({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: AppColors.silverDim),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14, color: AppColors.silverDim, height: 1.4)),
            if (action != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 220,
                child: OutlinedButton(
                  onPressed: action!.$2,
                  child: Text(action!.$1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}