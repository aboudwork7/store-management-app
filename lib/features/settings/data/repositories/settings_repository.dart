import 'package:flutter/material.dart' show ThemeMode;

import '../../../../core/storage/preferences_service.dart';

import '../models/settings_model.dart';

class SettingsRepository {
  final PreferencesService _preferencesService;

  SettingsRepository(
    this._preferencesService,
  );

  // Load saved application settings.

  Future<SettingsModel> loadSettings() async {
    final languageCode =
        await _preferencesService.getLanguageCode();

    final themeMode =
        await _preferencesService.getThemeMode();

    final textScale =
        await _preferencesService.getTextScale();

    return SettingsModel(
      language: SettingsLanguage.fromCode(
        languageCode,
      ),

      theme: SettingsTheme.fromValue(
        themeMode.name,
      ),

      textSize: _resolveTextSize(textScale),
    );
  }

  // Save application language.

  Future<void> saveLanguage(
    SettingsLanguage language,
  ) async {
    await _preferencesService.setLanguageCode(
      language.code,
    );
  }

  // Save application theme.

  Future<void> saveTheme(
    SettingsTheme theme,
  ) async {
    final themeMode = switch (theme) {
      SettingsTheme.system => ThemeMode.system,
      SettingsTheme.light => ThemeMode.light,
      SettingsTheme.dark => ThemeMode.dark,
    };

    await _preferencesService.setThemeMode(
      themeMode,
    );
  }

  // Save application text size.

  Future<void> saveTextSize(
    SettingsTextSize textSize,
  ) async {
    await _preferencesService.setTextScale(
      textSize.scale,
    );
  }

  // Resolve the nearest supported text size.

  SettingsTextSize _resolveTextSize(
    double scale,
  ) {
    if (!scale.isFinite) {
      return SettingsTextSize.normal;
    }

    return SettingsTextSize.values.reduce(
      (current, next) {
        final currentDifference =
            (current.scale - scale).abs();

        final nextDifference =
            (next.scale - scale).abs();

        return nextDifference < currentDifference
            ? next
            : current;
      },
    );
  }
}