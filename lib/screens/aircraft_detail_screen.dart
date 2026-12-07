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
import 'vibration_screen.dart';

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

    return Scaffold(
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
                case 'vibro':
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const VibrationScreen()));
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
                value: 'vibro',
                child: ListTile(
                  leading: Icon(Icons.graphic_eq),
                  title: Text('Вибродиагностика'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
          const SizedBox(height: 8),
          FilledButton(
            onPressed: vm.hasAllInputs ? () => _calculate(context, vm) : null,
            child: vm.saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('РАССЧИТАТЬ'),
          ),
          if (vm.error != null) ...[
            const SizedBox(height: 8),
            Text(vm.error!,
                style: const TextStyle(color: AppColors.danger, fontSize: 13)),
          ],
          const SizedBox(height: 18),
          SectionCard(
            title: 'Данные борта',
            child: Column(
              children: [
                KvRow('MTOW', '${ac.mtow.toStringAsFixed(0)} кг'),
                KvRow('Вес пустого',
                    '${ac.emptyWeight.toStringAsFixed(1)} кг @ ${ac.emptyArm.toStringAsFixed(0)} мм'),
                KvRow('База / datum', ac.datumDescription),
                KvRow('САХ', '${ac.macLength.toStringAsFixed(0)} мм'),
                KvRow('Плечи', ac.armSource.isEmpty ? '—' : ac.armSource,
                    valueColor: ac.calibrated
                        ? AppColors.amber
                        : AppColors.silver),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _ResultCard(
            result: result,
            rangeFrom: range.from,
            rangeTo: range.to,
          ),
          
          if (result != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final summary = 'Вес: ${result.totalWeight.toStringAsFixed(1)} кг, '
                                'ЦТ: ${result.cgPercentMac.toStringAsFixed(1)}% САХ.';
                
                await widget.repo.saveWeightForReport(ac.id, summary);
                
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Добавлено в отчет: $summary'),
                      backgroundColor: AppColors.panelAlt,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.receipt_long, color: AppColors.amber),
              label: const Text('ДОБАВИТЬ В ОТЧЕТ', 
                style: TextStyle(color: AppColors.amber, fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.amber.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],

          const SizedBox(height: 14),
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
                    MaterialPageRoute(builder: (_) => const VibrationScreen()),
                  ),
                  icon: const Icon(Icons.graphic_eq, size: 20),
                  label: const Text('ВИБРО'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _calculate(BuildContext context, WeighingViewModel vm) async {
    final ok = await vm.calculateAndSave();
    if (!mounted || !ok) return;

    final r = vm.result;
    if (r == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Сохранено: ${r.totalWeight.toStringAsFixed(1)} кг, '
          '${r.cgPercentMac.toStringAsFixed(1)} % САХ',
        ),
        action: SnackBarAction(
          label: 'В пустой вес',
          onPressed: () => vm.setAsEmptyWeight(),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final CgResult? result;
  final double rangeFrom;
  final double rangeTo;

  const _ResultCard({
    required this.result,
    required this.rangeFrom,
    required this.rangeTo,
  });

  @override
  Widget build(BuildContext context) {
    final r = result;
    final weightColor = r == null
        ? AppColors.silverDim
        : (r.overMtow ? AppColors.danger : AppColors.neon);

    return SectionCard(
      title: 'Результат',
      trailing: _statusChip(r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                r == null ? '—' : r.totalWeight.toStringAsFixed(1),
                style: TextStyle(
                    fontSize: 46,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: weightColor),
              ),
              const SizedBox(width: 6),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('кг',
                    style: TextStyle(fontSize: 16, color: AppColors.silverDim)),
              ),
              const Spacer(),
              if (r != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('момент',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.silverDim)),
                    Text('${r.totalMoment.toStringAsFixed(0)} кг·мм',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    Text('ЦТ ${r.cgArm.toStringAsFixed(0)} мм',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.silverDim)),
                  ],
                ),
            ],
          ),
          if (r != null && r.overMtow)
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
            result: r,
            rangeFrom: rangeFrom,
            rangeTo: rangeTo,
          ),
        ],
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