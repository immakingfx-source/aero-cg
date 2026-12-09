import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'vibration_calculator_screen.dart';
import 'ar_horizon_screen.dart'; // Мы создали его ранее

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Инструменты')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ToolCard(
            title: 'Калькулятор вибраций',
            subtitle: 'Перевод частот (Гц) в обороты двигателя и винта',
            icon: Icons.graphic_eq,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VibrationCalculatorScreen())),
          ),
          const SizedBox(height: 12),
          _ToolCard(
            title: 'AR-уровень',
            subtitle: 'Проверка выставки самолета по линии горизонта',
            icon: Icons.camera_alt,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ArHorizonScreen())),
          ),
        ],
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _ToolCard({required this.title, required this.subtitle, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.panel,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Icon(icon, color: AppColors.amber, size: 32),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Text(subtitle, style: const TextStyle(color: AppColors.silverDim)),
        trailing: const Icon(Icons.chevron_right, color: AppColors.silverDim),
        onTap: onTap,
      ),
    );
  }
}