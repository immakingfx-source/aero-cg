import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cg_result.dart';
import '../models/my_aircraft.dart';
import '../services/aircraft_repository.dart';
import '../theme/app_theme.dart';
import '../viewmodels/weighing_viewmodel.dart';
import '../widgets/cg_scale.dart';
import '../widgets/common.dart';
import '../widgets/weighing_input_block.dart';
import 'calibration_screen.dart';
import 'defect_log_screen.dart';
import 'tools_screen.dart';

class AircraftDetailScreen extends StatefulWidget {
  final String aircraftId;
  const AircraftDetailScreen({super.key, required this.aircraftId});

  @override
  State<AircraftDetailScreen> createState() => _AircraftDetailScreenState();
}

class _AircraftDetailScreenState extends State<AircraftDetailScreen> {
  final _repo = AircraftRepository();
  MyAircraft? _aircraft;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await _repo.byId(widget.aircraftId);
    if (!mounted) return;
    setState(() {
      _aircraft = a;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final aircraft = _aircraft;
    if (aircraft == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Борт не найден')),
      );
    }

    return ChangeNotifierProvider(
      create: (_) => WeighingViewModel(_repo, aircraft),
      child: _WeighingView(repo: _repo, aircraft: aircraft),
    );
  }
}

class _WeighingView extends StatefulWidget {
  final AircraftRepository repo;
  final MyAircraft aircraft;

  const _WeighingView({required this.repo, required this.aircraft});

  @override
  State<_WeighingView> createState() => _WeighingViewState();
}

class _WeighingViewState extends State<_WeighingView> {
  final _left = TextEditingController();
  final _right = TextEditingController();
  final _third = TextEditingController();
  bool _isLoadingWeights = true; // Флаг, чтобы не показывать пустые поля до загрузки

  @override
  void initState() {
    super.initState();
    _loadLastWeights(); // Загружаем ОДИН РАЗ при старте
  }

  Future<void> _loadLastWeights() async {
    final last = await widget.repo.lastWeighing(widget.aircraft.id);
    if (last != null && mounted) {
      setState(() {
        _left.text = last['left'] ?? '';
        _right.text = last['right'] ?? '';
        _third.text = last['third'] ?? '';
      });
      
      // Обновляем ViewModel, чтобы расчет пошел сразу с загруженными весами
      final vm = context.read<WeighingViewModel>();
      vm.setLeft(_left.text);
      vm.setRight(_right.text);
      vm.setThird(_third.text);
    }
    if (mounted) setState(() => _isLoadingWeights = false);
  }

  Future<void> _saveWeights(WeighingViewModel vm) async {
    await widget.repo.saveLastWeighing(widget.aircraft.id, {
      'left': _left.text,
      'right': _right.text,
      'third': _third.text,
    });
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    _third.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WeighingViewModel>();
    final ac = vm.aircraft;
    final result = vm.result;
    final range = vm.percentRange;

    // Убираем addPostFrameCallback ОТСЮДА (он теперь в initState)
    // ... дальше идет return WillPopScope ...

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_left.text.isEmpty) {
        final last = await widget.repo.lastWeighing(ac.id);
        if (last != null) {
          setState(() {
            _left.text = last['left'] ?? '';
            _right.text = last['right'] ?? '';
            _third.text = last['third'] ?? '';
          });
        }
      }
    });

    return WillPopScope(
      onWillPop: () async {
        await _saveWeights(vm);
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(ac.registration,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              Text(ac.typeName,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.silverDim)),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              color: AppColors.panelAlt,
              onSelected: (value) async {
                switch (value) {
                  case 'log':
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => DefectLogScreen(aircraft: ac)));
                  case 'calib':
                    final changed = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                          builder: (_) => CalibrationScreen(aircraft: ac)),
                    );
                    if (changed == true) {
                      final fresh = await widget.repo.byId(ac.id);
                      if (fresh != null && mounted) {
                        setState(() {
                          context.read<WeighingViewModel>().aircraft = fresh;
                        });
                      }
                    }
                  case 'tools':
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const ToolsScreen()));
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'log',
                  child: ListTile(
                    leading: Icon(Icons.fact_check_outlined),
                    title: Text('Лог осмотра'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'calib',
                  child: ListTile(
                    leading: Icon(Icons.straighten),
                    title: Text('Замеры'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'tools',
                  child: ListTile(
                    leading: Icon(Icons.build),
                    title: Text('Инструменты'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              WeighingInputBlock(
                aircraft: ac,
                leftCtrl: _left,
                rightCtrl: _right,
                thirdCtrl: _third,
                onLeft: vm.setLeft,
                onRight: vm.setRight,
                onThird: vm.setThird,
              ),
              const SizedBox(height: 4),
              if (vm.error != null) ...[
                const SizedBox(height: 8),
                Text(vm.error!,
                    style: const TextStyle(color: AppColors.danger, fontSize: 13)),
              ],
              const SizedBox(height: 12),
              SectionCard(
                title: 'Результат',
                trailing: _statusChip(result),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          result == null ? '—' : result.totalWeight.toStringAsFixed(1),
                          style: TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w800,
                              height: 1,
                              color: result?.overMtow == true ? AppColors.danger : AppColors.neon),
                        ),
                        const SizedBox(width: 6),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Text('кг',
                              style: TextStyle(fontSize: 16, color: AppColors.silverDim)),
                        ),
                        const Spacer(),
                        if (result != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('ЦТ ${result.cgArm.toStringAsFixed(0)} мм',
                                  style: const TextStyle(
                                      fontSize: 11, color: AppColors.silverDim)),
                            ],
                          ),
                      ],
                    ),
                    if (result != null && result.overMtow)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('ПЕРЕГРУЗ: превышен MTOW',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: AppColors.danger)),
                      ),
                    const SizedBox(height: 18),
                    CgScale(
                      result: result,
                      rangeFrom: range.from,
                      rangeTo: range.to,
                    ),
                    if (result != null) ...[
                      const SizedBox(height: 10),
                      _AddToReportButton(result: result, aircraftId: ac.id),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => DefectLogScreen(aircraft: ac)),
                      ),
                      icon: const Icon(Icons.fact_check_outlined, size: 20),
                      label: const Text('ОСМОТР'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ToolsScreen()),
                      ),
                      icon: const Icon(Icons.build, size: 20),
                      label: const Text('ИНСТРУМЕНТЫ'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(CgResult? r) {
    final status = r?.status ?? CgStatus.unknown;
    final color = switch (status) {
      CgStatus.ok => AppColors.neon,
      CgStatus.nearLimit => AppColors.amber,
      CgStatus.outOfEnvelope => AppColors.danger,
      CgStatus.unknown => AppColors.silverDim,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(status.label,
          style: TextStyle(
              fontSize: 10,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }
}

class _AddToReportButton extends StatelessWidget {
  final CgResult result;
  final String aircraftId;
  const _AddToReportButton({required this.result, required this.aircraftId});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _showWeightMenu(context),
        icon: const Icon(Icons.receipt_long, color: AppColors.amber),
        label: const Text('ДОБАВИТЬ В ОТЧЕТ', 
          style: TextStyle(color: AppColors.amber, fontWeight: FontWeight.bold)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.amber.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  void _showWeightMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.panel,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('Какой это вес?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            _menuItem(ctx, 'Пустой (Empty)', 'empty'),
            _menuItem(ctx, 'Заправленный (Ramp)', 'ramp'),
            _menuItem(ctx, 'С экипажем (Takeoff)', 'takeoff'),
            _menuItem(ctx, 'Максимальный (Max)', 'max'),
          ],
        ),
      ),
    );
  }

  Widget _menuItem(BuildContext context, String title, String type) {
    return ListTile(
      title: Text(title),
      onTap: () async {
        Navigator.pop(context);
        
        // Вот тут мы формируем строку
        final summary = 'Вес: ${result.totalWeight.toStringAsFixed(1)} кг, ЦТ: ${result.cgPercentMac.toStringAsFixed(1)}% САХ.';
        
        // А ВОТ ТУТ ВАЖНЫЙ МОМЕНТ: передаем type вторым аргументом
        await AircraftRepository().saveWeightForReport(aircraftId, type, summary);
        
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Добавлено: $title'), backgroundColor: AppColors.panelAlt),
          );
        }
      },
    );
  }

  String _label(String type) => switch (type) {
    'empty' => 'Пустой',
    'ramp' => 'Заправленный',
    'takeoff' => 'С экипажем',
    'max' => 'Максимальный',
    _ => 'Вес'
  };
}