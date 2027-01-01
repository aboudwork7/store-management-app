import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  final SharedPreferencesAsync _preferences;

  static const String _languageKey = 'app_language';
  static const String _themeKey = 'app_theme';
  static const String _textScaleKey = 'app_text_scale';

  PreferencesService({
    SharedPreferencesAsync? preferences,
  }) : _preferences =
            preferences ?? SharedPreferencesAsync();

  // Language

  Future<String> getLanguageCode() async {
    final language =
        await _preferences.getString(_languageKey);

    return language == 'en' ? 'en' : 'ar';
  }

  Future<void> setLanguageCode(String languageCode) async {
    if (languageCode != 'ar' && languageCode != 'en') {
      throw ArgumentError('Unsupported language');
    }

    await _preferences.setString(
      _languageKey,
      languageCode,
    );
  }

  // Theme

  Future<ThemeMode> getThemeMode() async {
    final value =
        await _preferences.getString(_themeKey);

    switch (value) {
      case 'light':
        return ThemeMode.light;

      case 'dark':
        return ThemeMode.dark;

      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode themeMode) async {
    await _preferences.setString(
      _themeKey,
      themeMode.name,
    );
  }

  // Text scale

  Future<double> getTextScale() async {
    final value =
        await _preferences.getDouble(_textScaleKey);

    if (value == null ||
        !value.isFinite ||
        value < 0.8 ||
        value > 1.5) {
      return 1.0;
    }

    return value;
  }

  Future<void> setTextScale(double value) async {
    if (!value.isFinite ||
        value < 0.8 ||
        value > 1.5) {
      throw ArgumentError('Invalid text scale');
    }

    await _preferences.setDouble(
      _textScaleKey,
      value,
    );
  }
}