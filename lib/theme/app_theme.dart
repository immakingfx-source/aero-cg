import 'package:flutter/material.dart';

/// Тёмная тема для работы на улице: матовый чёрный, серебро, неоновый акцент.
class AppColors {
  static const matte = Color(0xFF1A1A1A);
  static const panel = Color(0xFF232323);
  static const panelAlt = Color(0xFF2C2C2C);
  static const silver = Color(0xFFC9CDD2);
  static const silverDim = Color(0xFF8A9096);
  static const steel = Color(0xFF6E757C);
  static const neon = Color(0xFF39FF88); // активные кнопки / «в норме»
  static const amber = Color(0xFFFFB020); // внимание
  static const danger = Color(0xFFFF4D4F); // вне конверта / перегруз
  static const line = Color(0xFF3A3A3A);
}

class AppTheme {
  static ThemeData build() {
    final base = ThemeData.dark(useMaterial3: true);

    const label = TextStyle(
      color: AppColors.silver,
      fontSize: 13,
      letterSpacing: 0.4,
      fontWeight: FontWeight.w600,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.matte,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.neon,
        secondary: AppColors.amber,
        surface: AppColors.panel,
        onPrimary: Colors.black,
        onSurface: AppColors.silver,
        error: AppColors.danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.matte,
        foregroundColor: AppColors.silver,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.silver,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
      textTheme: base.textTheme
          .apply(bodyColor: AppColors.silver, displayColor: AppColors.silver)
          .copyWith(
            bodyMedium: const TextStyle(fontSize: 16, color: AppColors.silver),
            bodySmall: const TextStyle(fontSize: 13, color: AppColors.silverDim),
            titleLarge: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.silver),
          ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.panelAlt,
        labelStyle: label,
        hintStyle: const TextStyle(color: AppColors.silverDim, fontSize: 15),
        helperStyle: const TextStyle(color: AppColors.silverDim, fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.neon, width: 1.6),
        ),
      ),
      // Крупные кнопки: перчатки, солнце, вибрация.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(58),
          backgroundColor: AppColors.neon,
          foregroundColor: Colors.black,
          textStyle: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          foregroundColor: AppColors.neon,
          side: const BorderSide(color: AppColors.neon, width: 1.2),
          textStyle: const TextStyle(
              fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.6),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.amber),
      ),
      cardTheme: CardThemeData(
        color: AppColors.panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.panelAlt,
        selectedColor: AppColors.neon.withValues(alpha: 0.18),
        labelStyle: const TextStyle(color: AppColors.silver, fontSize: 14),
        side: const BorderSide(color: AppColors.line),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.panelAlt,
        contentTextStyle: TextStyle(color: AppColors.silver, fontSize: 15),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.panel,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.silver,
        textColor: AppColors.silver,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.neon,
        foregroundColor: Colors.black,
      ),
    );
  }
}
