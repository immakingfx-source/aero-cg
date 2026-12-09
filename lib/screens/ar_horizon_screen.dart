import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:flutter/foundation.dart';

import '../theme/app_theme.dart';

/// AR-уровень в горизонтальном положении — телефон держат как фотоаппарат,
/// экраном к себе, длинной стороной вдоль горизонта.
///
/// Ось корпуса не совпадает с осью экрана: при повороте в ландшафт система
/// разворачивает картинку, а датчик продолжает мерить в осях железа. Поэтому
/// к углу проекции силы тяжести добавляется поправка на текущую ориентацию.
///
/// Работает в обоих ландшафтах: поправка определяется по знаку x.
class ArHorizonScreen extends StatefulWidget {
  const ArHorizonScreen({super.key});

  @override
  State<ArHorizonScreen> createState() => _ArHorizonScreenState();
}

class _ArHorizonScreenState extends State<ArHorizonScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _isInitialized = false;
  String? _errorMessage;

  StreamSubscription<AccelerometerEvent>? _accelSub;

  /// Отклонение от заданного угла, градусы. Это рисует painter и читает
  /// надпись — обновления идут без setState и без перестройки дерева.
  final ValueNotifier<double> _deviation = ValueNotifier<double>(0);

  /// Угол установки, выставляется крутилкой справа.
  final ValueNotifier<double> _target = ValueNotifier<double>(0);

  /// Поправка на ориентацию экрана: 0 в портрете, ±90 в ландшафте.
  double _screenOffset = 0;

  /// Сглаженный крен, градусы (сырой, без обнуления и без угла установки).
  double _rollFiltered = 0;

  /// Обнуление: положение, принятое за ноль.
  double _rollZero = 0;

  /// Коэффициент экспоненциального сглаживания.
  ///
  /// Заменяет прежний буфер из пяти отсчётов: O(1) вместо прохода по
  /// списку на каждом событии, и нет задержки в 100 мс, из-за которой
  /// линия «плыла» за телефоном.
  static const double _alpha = 0.35;

  /// Допуск «уровень», градусы. Влияет только на цвет, не на цифры.
  static const double _levelTolerance = 0.3;

  /// Ниже этого порога не трогаем нотифаер — экономит перерисовки.
  static const double _deadband = 0.01;

  /// Минимальная составляющая в плоскости экрана, чтобы определять
  /// ориентацию. Ниже — считаем, что данных мало, и держим прежнюю.
  static const double _minInPlane = 3.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Только ландшафт: инструмент рассчитан на горизонтальное положение.
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _initCamera();
    _initSensors();
  }

  // ---------------------------------------------------------------- camera

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _errorMessage = 'Камера не найдена');
        return;
      }

      // cameras[0] — не обязательно тыловая: на части устройств первой
      // идёт фронтальная, и тогда картинка зеркальная, а крен «наоборот».
      final rear = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        rear,
        ResolutionPreset.high,
        // Иначе камера занимает микрофон и ломает speech_to_text.
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      setState(() {
        _isInitialized = true;
        _errorMessage = null;
      });
    } on CameraException catch (e) {
      if (mounted) setState(() => _errorMessage = _cameraErrorText(e));
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Ошибка камеры: $e');
    }
  }

  String _cameraErrorText(CameraException e) {
    switch (e.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
        return 'Нет доступа к камере.\nРазрешите его в настройках приложения.';
      case 'CameraAccessRestricted':
        return 'Доступ к камере ограничен системой.';
      default:
        return 'Камера недоступна: ${e.code}';
    }
  }

  // --------------------------------------------------------------- sensors

  void _initSensors() {
    _accelSub?.cancel();
    _rollFiltered = 0;

    // gameInterval = 20 мс (50 Гц). Дефолтный normalInterval — 200 мс,
    // с ним линия дёргается рывками по пять кадров.
    _accelSub = accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen(
      _onAccel,
      onError: (Object e) {
        if (mounted) {
          debugPrint('Датчик недоступен: $e');
          setState(() => _errorMessage = 'Акселерометр недоступен: $e');
        }
      },
      cancelOnError: false,
    );
  }

  void _onAccel(AccelerometerEvent e) {
    final ax = e.x;
    final ay = e.y;

    // Оси устройства: x — вправо, y — вверх вдоль экрана, z — на зрителя.
    // Они привязаны к корпусу и не поворачиваются вместе с экраном.
    //
    // В ландшафте «верх мира» лежит вдоль ±x, поэтому atan2(x, y) без
    // поправки даёт ±90 на ровном телефоне. Поправка снимает эти 90°.
    final inPlane = math.max(ax.abs(), ay.abs());
    if (inPlane >= _minInPlane) {
      // y доминирует — телефон вертикально; x доминирует — горизонтально,
      // и знак x говорит, каким боком повернули.
      final next = ay.abs() >= ax.abs() ? 0.0 : (ax < 0 ? 90.0 : -90.0);
      if (next != _screenOffset) {
        _screenOffset = next;
        // Смена ориентации сдвигает угол сразу на 90°: сглаживаем заново,
        // иначе линия секунду ползёт через полэкрана.
        _rollFiltered = math.atan2(ax, ay) * 180 / math.pi + _screenOffset;
      }
    }

    final raw = math.atan2(ax, ay) * 180 / math.pi + _screenOffset;
    _rollFiltered += (raw - _rollFiltered) * _alpha;

    final next = _rollFiltered - _rollZero - _target.value;
    if ((next - _deviation.value).abs() > _deadband) {
      _deviation.value = next;
    }
  }

  // ------------------------------------------------------------- lifecycle

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      // Без этого при возврате из другого приложения превью замирает
      // или падает с CameraException.
      _accelSub?.cancel();
      _accelSub = null;
      controller.dispose();
      _controller = null;
      if (mounted) setState(() => _isInitialized = false);
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
      _initSensors();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accelSub?.cancel();
    _controller?.dispose();
    _deviation.dispose();
    _target.dispose();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  // ------------------------------------------------------------------- ui

  /// Текущее положение принимаем за ноль. Угол установки не трогаем:
  /// это отдельная настройка.
  void _zeroHere() {
    _rollZero += _deviation.value + _target.value;
    _deviation.value = 0;
    HapticFeedback.mediumImpact();
  }

  void _setTarget(double value) {
    _target.value = value;
    _deviation.value = _rollFiltered - _rollZero - value;
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('AR-уровень')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.silver),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() => _errorMessage = null);
                    _initCamera();
                    _initSensors();
                  },
                  child: const Text('Повторить'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: _buildPreview(_controller!)),

          // Линия. CustomPaint с repaint: не перестраивает дерево виджетов
          // ни на одном отсчёте датчика — painter просто перерисовывается.
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _HorizonPainter(
                  deviation: _deviation,
                  tolerance: _levelTolerance,
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: SafeArea(
              minimum: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Stack(
                children: [
                  // Крутилка угла установки.
                  Align(
                    alignment: Alignment.centerRight,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _target,
                      builder: (context, value, _) => _AngleDial(
                        value: value,
                        onChanged: _setTarget,
                        onReset: () => _setTarget(0),
                      ),
                    ),
                  ),

                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Readout(deviation: _deviation, target: _target),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: _zeroHere,
                            icon: const Icon(Icons.my_location, size: 18),
                            label: const Text('ОБНУЛИТЬ'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      icon: const Icon(Icons.close,
                          color: Colors.white, size: 28),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Превью с сохранением пропорций: в Positioned.fill у CameraPreview
  /// жёсткие constraints, AspectRatio их игнорирует и картинка растягивается.
  Widget _buildPreview(CameraController controller) {
    final size = controller.value.previewSize;
    if (size == null) return CameraPreview(controller);

    // previewSize приходит в ландшафтной ориентации — стороны не меняем,
    // экран и так горизонтальный.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ readout

class _Readout extends StatelessWidget {
  const _Readout({required this.deviation, required this.target});

  final ValueListenable<double> deviation;
  final ValueListenable<double> target;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: deviation,
      builder: (context, d, _) {
        final level = d.abs() <= _ArHorizonScreenState._levelTolerance;
        final t = target.value;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: level ? AppColors.neon : AppColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (t != 0) ...[
                Text(
                  'ЦЕЛЬ ${t.toStringAsFixed(1)}°',
                  style: const TextStyle(
                    color: AppColors.silverDim,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Text(
                level ? 'УРОВЕНЬ' : '${d > 0 ? '+' : ''}${d.toStringAsFixed(1)}°',
                style: TextStyle(
                  color: level ? AppColors.neon : Colors.white,
                  fontSize: level ? 18 : 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// -------------------------------------------------------------------- dial

/// Крутилка угла установки. Тянем по кругу, шаг 0.5°, двойной тап — сброс.
class _AngleDial extends StatefulWidget {
  const _AngleDial({
    required this.value,
    required this.onChanged,
    required this.onReset,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;

  static const double size = 92;
  static const double min = -30;
  static const double max = 30;
  static const double step = 0.5;

  @override
  State<_AngleDial> createState() => _AngleDialState();
}

class _AngleDialState extends State<_AngleDial> {
  double? _lastPointer;

  double _angleAt(Offset local) {
    const c = Offset(_AngleDial.size / 2, _AngleDial.size / 2);
    return math.atan2(local.dy - c.dy, local.dx - c.dx);
  }

  void _update(Offset local) {
    final a = _angleAt(local);
    final prev = _lastPointer;
    _lastPointer = a;
    if (prev == null) return;

    var delta = a - prev;
    // Переход через ±π: иначе на развороте прилетает скачок на 360°.
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;

    final raw = widget.value + delta * 180 / math.pi;
    final snapped = ((raw / _AngleDial.step).round() * _AngleDial.step)
        .clamp(_AngleDial.min, _AngleDial.max)
        .toDouble();

    if (snapped != widget.value) {
      HapticFeedback.selectionClick();
      widget.onChanged(snapped);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _AngleDial.size,
      height: _AngleDial.size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _lastPointer = _angleAt(d.localPosition),
        onPanUpdate: (d) => _update(d.localPosition),
        onPanEnd: (_) => _lastPointer = null,
        onPanCancel: () => _lastPointer = null,
        onDoubleTap: widget.onReset,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _DialPainter(value: widget.value),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.value == 0
                      ? '0°'
                      : '${widget.value > 0 ? '+' : ''}'
                          '${widget.value.toStringAsFixed(1)}°',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Text(
                  'УГОЛ',
                  style: TextStyle(
                    color: AppColors.silverDim,
                    fontSize: 9,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({required this.value});

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    final plate = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius - 3, plate);

    final ring = Paint()
      ..color = value == 0
          ? Colors.white.withValues(alpha: 0.35)
          : AppColors.neon.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, radius - 3, ring);

    // Засечки через 5°, длинные — на десятках.
    for (var deg = -30; deg <= 30; deg += 5) {
      final a = (deg - 90) * math.pi / 180;
      final major = deg % 10 == 0;
      final outer = radius - 6;
      final inner = outer - (major ? 9 : 5);

      final p = Paint()
        ..color = Colors.white.withValues(alpha: major ? 0.55 : 0.28)
        ..strokeWidth = major ? 1.6 : 1.2
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        center + Offset(math.cos(a) * inner, math.sin(a) * inner),
        center + Offset(math.cos(a) * outer, math.sin(a) * outer),
        p,
      );
    }

    // Указатель текущего угла.
    final a = (value - 90) * math.pi / 180;
    final pointer = Paint()
      ..color = AppColors.neon
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center + Offset(math.cos(a) * (radius - 20), math.sin(a) * (radius - 20)),
      center + Offset(math.cos(a) * (radius - 8), math.sin(a) * (radius - 8)),
      pointer,
    );
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) => old.value != value;
}

// ----------------------------------------------------------------- painter

class _HorizonPainter extends CustomPainter {
  _HorizonPainter({required this.deviation, required this.tolerance})
      : super(repaint: deviation);

  final ValueListenable<double> deviation;
  final double tolerance;

  @override
  void paint(Canvas canvas, Size size) {
    final d = deviation.value;
    final level = d.abs() <= tolerance;
    final color = level ? AppColors.neon : AppColors.amber;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final half =
        math.sqrt(size.width * size.width + size.height * size.height) / 2;

    canvas.save();
    // Начало координат — центр экрана, поэтому проём всегда в центре:
    // он не зависит ни от угла, ни от вертикального смещения.
    canvas.translate(cx, cy);

    // ЗНАК. Отрицательный угол в Flutter — поворот против часовой. Если
    // телефон ушёл по часовой, горизонт в кадре уходит против часовой,
    // и линия должна идти за ним.
    canvas.rotate(d * math.pi / 180);

    const gap = 58.0;

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final line = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(-half, 0), Offset(-gap, 0), shadow);
    canvas.drawLine(Offset(gap, 0), Offset(half, 0), shadow);
    canvas.drawLine(Offset(-half, 0), Offset(-gap, 0), line);
    canvas.drawLine(Offset(gap, 0), Offset(half, 0), line);

    // Плечики у проёма, оба вверх — линия остаётся симметричной.
    const shoulder = 13.0;
    canvas.drawLine(Offset(-gap, 0), Offset(-gap, -shoulder), line);
    canvas.drawLine(Offset(gap, 0), Offset(gap, -shoulder), line);

    canvas.restore();

    // Неподвижное перекрестие в центре — цель, к которой ведут линию.
    final cross = Paint()
      ..color = Colors.white.withValues(alpha: level ? 0.85 : 0.4)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(cx - 26, cy), Offset(cx - 10, cy), cross);
    canvas.drawLine(Offset(cx + 10, cy), Offset(cx + 26, cy), cross);
  }

  // Перерисовкой управляет notifier через repaint:, сравнивать нечего.
  @override
  bool shouldRepaint(covariant _HorizonPainter old) => false;
}
