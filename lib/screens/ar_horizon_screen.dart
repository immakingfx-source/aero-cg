import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../theme/app_theme.dart';

class ArHorizonScreen extends StatefulWidget {
  const ArHorizonScreen({super.key});

  @override
  State<ArHorizonScreen> createState() => _ArHorizonScreenState();
}

class _ArHorizonScreenState extends State<ArHorizonScreen> {
  CameraController? _controller;
  bool _isInitialized = false;
  
  double _roll = 0.0; // Крен (наклон влево/вправо)
  StreamSubscription? _accelSub;

  @override
  void initState() {
    super.initState();
    _initCamera();
    _initSensors();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
      _controller = CameraController(cameras[0], ResolutionPreset.high);
      await _controller!.initialize();
      if (mounted) setState(() => _isInitialized = true);
    } catch (e) {
      debugPrint('Camera error: $e');
    }
  }

  void _initSensors() {
    _accelSub = accelerometerEventStream().listen((event) {
      if (!mounted) return;
      setState(() {
        // Вычисляем крен телефона
        _roll = math.atan2(event.x, event.z) * 180 / math.pi;
      });
    });
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Видеопоток с камеры
          Positioned.fill(child: CameraPreview(_controller!)),
          
          // Линия горизонта, которая наклоняется вместе с телефоном
          Center(
            child: Transform.rotate(
              angle: -_roll * math.pi / 180,
              child: Container(
                height: 2,
                width: double.infinity,
                color: AppColors.neon.withValues(alpha: 0.8),
              ),
            ),
          ),
          
          // Текст с углом крена
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'КРЕН: ${_roll.toStringAsFixed(1)}°',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
          
          // Кнопка закрытия
          Positioned(
            top: 40,
            right: 20,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}