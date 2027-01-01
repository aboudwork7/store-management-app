import 'package:equatable/equatable.dart';

import '../../data/models/settings_model.dart';

// Settings loading status.

enum SettingsLoadStatus {
  initial,
  loading,
  success,
  failure,
}

// Settings saving status.

enum SettingsSaveStatus {
  idle,
  saving,
  success,
  failure,
}

// Settings actions.

enum SettingsAction {
  changeLanguage,
  changeTheme,
  changeTextSize,
}

// Settings state.

class SettingsState extends Equatable {
  final SettingsModel settings;

  final SettingsLoadStatus loadStatus;

  final SettingsSaveStatus saveStatus;

  final SettingsAction? action;

  const SettingsState({
    this.settings = SettingsModel.defaults,
    this.loadStatus = SettingsLoadStatus.initial,
    this.saveStatus = SettingsSaveStatus.idle,
    this.action,
  });

  // Loading status getters.

  bool get isInitial =>
      loadStatus == SettingsLoadStatus.initial;

  bool get isLoading =>
      loadStatus == SettingsLoadStatus.loading;

  bool get isReady =>
      loadStatus == SettingsLoadStatus.success;

  bool get isLoadFailure =>
      loadStatus == SettingsLoadStatus.failure;

  // Saving status getters.

  bool get isSaving =>
      saveStatus == SettingsSaveStatus.saving;

  bool get isSaveSuccess =>
      saveStatus == SettingsSaveStatus.success;

  bool get isSaveFailure =>
      saveStatus == SettingsSaveStatus.failure;

  // Check whether settings can be changed.

  bool get canChangeSettings =>
      isReady && !isSaving;

  // Action getters.

  bool get isChangingLanguage =>
      isSaving &&
      action == SettingsAction.changeLanguage;

  bool get isChangingTheme =>
      isSaving &&
      action == SettingsAction.changeTheme;

  bool get isChangingTextSize =>
      isSaving &&
      action == SettingsAction.changeTextSize;

  // Current settings getters.

  SettingsLanguage get language =>
      settings.language;

  SettingsTheme get theme =>
      settings.theme;

  SettingsTextSize get textSize =>
      settings.textSize;

  String get languageCode =>
      settings.languageCode;

  double get textScale =>
      settings.textScale;

  // Copy settings state.

  SettingsState copyWith({
    SettingsModel? settings,
    SettingsLoadStatus? loadStatus,
    SettingsSaveStatus? saveStatus,
    SettingsAction? action,
    bool clearAction = false,
  }) {
    return SettingsState(
      settings: settings ?? this.settings,

      loadStatus: loadStatus ?? this.loadStatus,

      saveStatus: clearAction
          ? SettingsSaveStatus.idle
          : saveStatus ?? this.saveStatus,

      action: clearAction
          ? null
          : action ?? this.action,
    );
  }

  @override
  List<Object?> get props => [
        settings,
        loadStatus,
        saveStatus,
        action,
      ];
}