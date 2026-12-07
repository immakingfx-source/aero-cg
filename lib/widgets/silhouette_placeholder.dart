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
    String assetPath = 'assets/silhouettes/default.png';
    
    // Группируем картинки по семействам
    if (templateId.startsWith('c172')) {
      assetPath = 'assets/silhouettes/cessna_172.png';
    } else if (templateId.startsWith('c182')) {
      assetPath = 'assets/silhouettes/cessna_182.png';
    } else if (templateId.startsWith('c150') || templateId.startsWith('c152') || templateId.startsWith('a152')) {
      assetPath = 'assets/silhouettes/cessna_150.png';
    } else if (templateId.startsWith('pa28') || templateId.startsWith('pa38')) {
      assetPath = 'assets/silhouettes/piper_pa28.png';
    } else if (templateId.startsWith('rv')) {
      assetPath = 'assets/silhouettes/rv7.png';
    } else if (templateId.startsWith('a22') || templateId.startsWith('a32')) {
      assetPath = 'assets/silhouettes/aeroprakt.png';
    } else if (templateId == 'icon_a5' || templateId == 'l42' || templateId == 'l142' || templateId == 'borey' || templateId == 'searey') {
      assetPath = 'assets/silhouettes/amphibian.png';
    }

    return Container(
      height: height,
      width: double.infinity,
      color: Colors.transparent,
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