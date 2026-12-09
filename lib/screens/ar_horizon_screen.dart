import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../theme/app_theme.dart';

/// AR-уровень: камера + акселерометр.
///
/// Крен и тангаж считаются в системе координат экрана, поэтому экран
/// жёстко фиксирован в портрете: при повороте в ландшафт оси датчика
/// разворачиваются относительно картинки и формула требует компенсации.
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

  /// Перестраиваем только HUD, а не CameraPreview.
  final ValueNotifier<_Attitude> _attitude =
      ValueNotifier<_Attitude>(_Attitude.zero);

  final List<double> _rollRaw = [];
  static const int _bufferSize = 5;

  /// Допуск «уровень», градусы. Влияет только на цвет/надпись, не на цифры.
  static const double _levelTolerance = 0.3;

  /// Обнуление: текущее положение принимается за ноль.
  double _rollZero = 0;
  double _pitchZero = 0;

  bool _held = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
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
    _rollRaw.clear();

    // Ошибки стрима приходят асинхронно, try/catch вокруг listen их не ловит.
    _accelSub = accelerometerEventStream().listen(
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
    if (!mounted) return;

    // Оси Android/Flutter: x — вправо, y — вверх вдоль экрана, z — на зрителя.
    //
    // Телефон держат вертикально, как камеру: y ≈ +9.8, z ≈ 0.
    // Значит крен — это atan2(ax, ay). Формула atan2(ax, az) верна только
    // для телефона, лежащего экраном вверх, а в этом положении камерой
    // никуда не смотрят.
    //
    // Знаки: опускание ПРАВОГО края даёт отрицательный roll.
    final roll = math.atan2(e.x, e.y) * 180 / math.pi;

    // Тангаж: куда смотрит камера — вверх или вниз.
    // Камера вверх => положительный.
    final pitch =
        math.atan2(-e.z, math.sqrt(e.x * e.x + e.y * e.y)) * 180 / math.pi;

    _pushRoll(roll);

    final avgRoll = _rollRaw.reduce((a, b) => a + b) / _rollRaw.length;

    if (_held) return;
    _attitude.value = _Attitude(
      avgRoll - _rollZero,
      pitch - _pitchZero,
    );
  }

  /// Кладёт угол в буфер, разворачивая через ±180.
  ///
  /// Без этого усреднение на границе −180/+180 даёт скачок: среднее от
  /// −179 и +179 равно нулю, а не 180.
  void _pushRoll(double raw) {
    if (_rollRaw.isNotEmpty) {
      final prev = _rollRaw.last;
      if (raw - prev > 180) {
        raw -= 360;
      } else if (raw - prev < -180) {
        raw += 360;
      }
    }
    _rollRaw.add(raw);
    if (_rollRaw.length > _bufferSize) _rollRaw.removeAt(0);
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
    _attitude.dispose();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  // ------------------------------------------------------------------- ui

  void _zeroHere() {
    final current = _attitude.value;
    // current уже с вычтенным смещением, поэтому новое смещение = сырое.
    _rollZero += current.roll;
    _pitchZero += current.pitch;
    _attitude.value = _Attitude.zero;
  }

  void _toggleHold() {
    setState(() => _held = !_held);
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

    final controller = _controller!;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: _buildPreview(controller)),

          Positioned.fill(
            child: ValueListenableBuilder<_Attitude>(
              valueListenable: _attitude,
              builder: (context, value, _) {
                final level = value.isLevel(_levelTolerance);
                return CustomPaint(
                  painter: _HorizonPainter(
                    roll: value.roll,
                    pitch: value.pitch,
                    color: level
                        ? AppColors.neon
                        : AppColors.amber.withValues(alpha: 0.9),
                  ),
                );
              },
            ),
          ),

          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
            child: ValueListenableBuilder<_Attitude>(
              valueListenable: _attitude,
              builder: (context, value, _) {
                final level = value.isLevel(_levelTolerance);
                return Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: level ? AppColors.neon : AppColors.line,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            level
                                ? 'УРОВЕНЬ'
                                : 'КРЕН ${value.roll.toStringAsFixed(1)}°   '
                                    'ТАНГАЖ ${value.pitch.toStringAsFixed(1)}°',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: level ? AppColors.neon : Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                          if (level)
                            Text(
                              '${value.roll.toStringAsFixed(1)}° / '
                              '${value.pitch.toStringAsFixed(1)}°',
                              style: const TextStyle(
                                color: AppColors.silverDim,
                                fontSize: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _zeroHere,
                            icon: const Icon(Icons.my_location, size: 18),
                            label: const Text('ОБНУЛИТЬ'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _toggleHold,
                            icon: Icon(
                              _held ? Icons.play_arrow : Icons.pause,
                              size: 18,
                            ),
                            label: Text(_held ? 'ПРОДОЛЖИТЬ' : 'ЗАМЕРЕТЬ'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),

          Positioned(
            top: 40,
            right: 12,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.pop(context),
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

    // previewSize приходит в ландшафтной ориентации — стороны меняем.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.height,
          height: size.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- model

class _Attitude {
  final double roll;
  final double pitch;

  const _Attitude(this.roll, this.pitch);

  static const zero = _Attitude(0, 0);

  bool isLevel(double tolerance) =>
      roll.abs() <= tolerance && pitch.abs() <= tolerance;
}

// ----------------------------------------------------------------- painter

class _HorizonPainter extends CustomPainter {
  final double roll;
  final double pitch;
  final Color color;

  /// Доля высоты экрана на градус тангажа. Привязано к размеру, чтобы на
  /// телефоне с другим экраном шкала читалась одинаково.
  static const double _pitchFactor = 0.012;

  /// Дальше этого линия не уходит, иначе уезжает под кнопки.
  static const double _pitchLimit = 0.42;

  _HorizonPainter({
    required this.roll,
    required this.pitch,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    final ppd = size.height * _pitchFactor; // пикселей на градус
    final offset = (pitch * ppd)
        .clamp(-size.height * _pitchLimit, size.height * _pitchLimit);
    final lineY = cy + offset;

    // 1. Неподвижная шкала тангажа по краям.
    //    Она не вращается и не ездит — линия движется относительно неё,
    //    поэтому видно, на сколько градусов ушла.
    _drawPitchScale(canvas, size, cy, ppd);

    // 2. Линия горизонта: перенос и поворот независимы, поэтому линия
    //    всегда остаётся горизонтальной в мире, а по тангажу уезжает
    //    от центра, не наклоняясь.
    _drawHorizon(canvas, size, cx, lineY);

    // 3. Неподвижное перекрестие центра.
    _drawCrosshair(canvas, size, offset.abs() < 2);
  }

  void _drawHorizon(Canvas canvas, Size size, double cx, double lineY) {
    final half = math.sqrt(size.width * size.width +
            size.height * size.height) /
        2;

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    final line = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.translate(cx, lineY);

    // ЗНАК. Опускание правого края телефона даёт отрицательный roll, а
    // горизонт в кадре при этом ПОДНИМАЕТСЯ вправо, то есть изображение
    // поворачивается против часовой. В Flutter отрицательный угол и есть
    // поворот против часовой, поэтому минус здесь нельзя: с ним линия
    // уходила вслед за телефоном и ошибка удваивалась.
    canvas.rotate(roll * math.pi / 180);

    const gap = 46.0;
    // Тень под линией — иначе на светлом небе её не видно.
    canvas.drawLine(Offset(-half, 0), Offset(-gap, 0), shadow);
    canvas.drawLine(Offset(gap, 0), Offset(half, 0), shadow);
    canvas.drawLine(Offset(-half, 0), Offset(-gap, 0), line);
    canvas.drawLine(Offset(gap, 0), Offset(half, 0), line);

    // Плечики у разрыва: помогают глазу поймать линию на пёстром фоне.
    const shoulder = 14.0;
    canvas.drawLine(
        Offset(-gap, 0), Offset(-gap, -shoulder), line);
    canvas.drawLine(
        Offset(gap, 0), Offset(gap, shoulder), line);

    canvas.restore();
  }

  void _drawPitchScale(Canvas canvas, Size size, double cy, double ppd) {
    final mark = Paint()
      ..color = Colors.white.withValues(alpha: 0.38)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    const labelStyle = TextStyle(
      color: Color(0x99FFFFFF),
      fontSize: 11,
      fontWeight: FontWeight.w600,
    );

    const inset = 10.0;
    const top = 100.0;    // не залезаем под крестик закрытия
    const bottom = 150.0; // и под панель снизу

    for (var deg = -30; deg <= 30; deg += 5) {
      if (deg == 0) continue;
      final y = cy + deg * ppd;
      if (y < top || y > size.height - bottom) continue;

      final major = deg % 10 == 0;
      final len = major ? 16.0 : 9.0;

      canvas.drawLine(
          Offset(inset, y), Offset(inset + len, y), mark);
      canvas.drawLine(Offset(size.width - inset - len, y),
          Offset(size.width - inset, y), mark);

      if (!major) continue;

      final tp = TextPainter(
        text: TextSpan(text: deg.abs().toString(), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(inset + len + 5, y - tp.height / 2));
      tp.paint(canvas,
          Offset(size.width - inset - len - 5 - tp.width, y - tp.height / 2));
    }

    // Нулевая засечка — ярче остальных, это цель.
    final zero = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(inset, cy), Offset(inset + 24, cy), zero);
    canvas.drawLine(Offset(size.width - inset - 24, cy),
        Offset(size.width - inset, cy), zero);
  }

  void _drawCrosshair(Canvas canvas, Size size, bool atCenter) {
    final cross = Paint()
      ..color = Colors.white.withValues(alpha: atCenter ? 0.9 : 0.45)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    const arm = 16.0;
    const gap = 8.0;
    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.drawLine(Offset(cx - arm, cy), Offset(cx - gap, cy), cross);
    canvas.drawLine(Offset(cx + gap, cy), Offset(cx + arm, cy), cross);
  }

  @override
  bool shouldRepaint(covariant _HorizonPainter old) =>
      old.roll != roll || old.pitch != pitch || old.color != color;
}
