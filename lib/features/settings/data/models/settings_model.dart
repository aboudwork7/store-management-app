import 'package:equatable/equatable.dart';

// Supported application languages.

enum SettingsLanguage {
  arabic('ar'),
  english('en');

  final String code;

  const SettingsLanguage(this.code);

  static SettingsLanguage fromCode(
    String? code,
  ) {
    return switch (code?.trim().toLowerCase()) {
      'en' => SettingsLanguage.english,
      _ => SettingsLanguage.arabic,
    };
  }
}

// Supported application themes.

enum SettingsTheme {
  system,
  light,
  dark;

  static SettingsTheme fromValue(
    String? value,
  ) {
    return switch (value?.trim().toLowerCase()) {
      'light' => SettingsTheme.light,
      'dark' => SettingsTheme.dark,
      _ => SettingsTheme.system,
    };
  }
}

// Supported text sizes.

enum SettingsTextSize {
  small(0.90),
  normal(1.00),
  large(1.15),
  extraLarge(1.30);

  final double scale;

  const SettingsTextSize(this.scale);

  static SettingsTextSize fromValue(
    String? value,
  ) {
    return switch (value?.trim().toLowerCase()) {
      'small' => SettingsTextSize.small,
      'large' => SettingsTextSize.large,
      'extralarge' => SettingsTextSize.extraLarge,
      _ => SettingsTextSize.normal,
    };
  }
}

// Application settings model.

class SettingsModel extends Equatable {
  final SettingsLanguage language;
  final SettingsTheme theme;
  final SettingsTextSize textSize;

  const SettingsModel({
    this.language = SettingsLanguage.arabic,
    this.theme = SettingsTheme.system,
    this.textSize = SettingsTextSize.normal,
  });

  // Default settings.

  static const SettingsModel defaults =
      SettingsModel();

  // Getters for stored preference values.

  String get languageCode => language.code;

  String get themeValue => theme.name;

  String get textSizeValue => textSize.name;

  double get textScale => textSize.scale;

  // Create settings from stored preferences.

  factory SettingsModel.fromValues({
    String? languageCode,
    String? themeMode,
    String? textSize,
  }) {
    return SettingsModel(
      language: SettingsLanguage.fromCode(
        languageCode,
      ),

      theme: SettingsTheme.fromValue(
        themeMode,
      ),

      textSize: SettingsTextSize.fromValue(
        textSize,
      ),
    );
  }

  // Update settings.

  SettingsModel copyWith({
    SettingsLanguage? language,
    SettingsTheme? theme,
    SettingsTextSize? textSize,
  }) {
    return SettingsModel(
      language: language ?? this.language,

      theme: theme ?? this.theme,

      textSize: textSize ?? this.textSize,
    );
  }

  @override
  List<Object?> get props => [
        language,
        theme,
        textSize,
      ];
}