import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SilhouettePlaceholder extends StatelessWidget {
  final String templateId;
  final double height;
  final bool compact;

  const SilhouettePlaceholder({
    super.key,
    required this.templateId,
    this.height = 150,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    // Маппинг ID из базы на имя файла в assets
    String assetPath = 'assets/silhouettes/default.png';
    if (templateId.contains('c172')) assetPath = 'assets/silhouettes/cessna_172.png';
    if (templateId.contains('c182')) assetPath = 'assets/silhouettes/cessna_182.png';
    if (templateId.contains('pa28')) assetPath = 'assets/silhouettes/piper_pa28.png';

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.transparent, // Фон прозрачный, как на макете
      ),
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          Icons.airplanemode_active,
          size: compact ? 40 : 80,
          color: AppColors.silverDim,
        ),
      ),
    );
  }
}