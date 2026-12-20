import 'package:material_ui/material_ui.dart';

class AppColors {
  static const primary = Color(0xFF1E824C);
  static const primaryDark = Color(0xFF145A32);
  static const accent = Color(0xFF52B788);
  static const bg = Color(0xFFE8F1E5);
  static const bgSoft = Color(0xFFDCEAD9);
  static const surface = Color(0xFFF7FAF6);
  static const textDark = Color(0xFF163B2A);
  static const danger = Color(0xFFC0392B);
}

final appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    surface: AppColors.surface,
  ),
  scaffoldBackgroundColor: AppColors.bg,
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.bg,
    foregroundColor: AppColors.textDark,
    elevation: 0,
  ),
);
