import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static final ThemeData lightTheme =
      _buildTheme(Brightness.light);

  static final ThemeData darkTheme =
      _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: brightness,
      ),
    );

    return theme.copyWith(
      textTheme: AppTextStyles.build(theme.textTheme),
    );
  }
}