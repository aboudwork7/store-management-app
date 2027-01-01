import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/settings_model.dart';
import '../../data/repositories/settings_repository.dart';

import 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  final SettingsRepository _repository;

  SettingsCubit(this._repository)
      : super(const SettingsState());

  // Initialize application settings.

  Future<void> initialize() {
    return loadSettings();
  }

  // Load saved settings.

  Future<void> loadSettings() async {
    if (isClosed ||
        state.isLoading ||
        state.isSaving) {
      return;
    }

    emit(
      state.copyWith(
        loadStatus: SettingsLoadStatus.loading,

        clearAction: true,
      ),
    );

    try {
      final settings =
          await _repository.loadSettings();

      if (isClosed) return;

      emit(
        state.copyWith(
          settings: settings,

          loadStatus: SettingsLoadStatus.success,
        ),
      );
    } catch (_) {
      if (isClosed) return;

      emit(
        state.copyWith(
          loadStatus: SettingsLoadStatus.failure,
        ),
      );
    }
  }

  // Change application language.

  Future<void> changeLanguage(
    SettingsLanguage language,
  ) async {
    if (!state.canChangeSettings ||
        state.language == language) {
      return;
    }

    await _saveSettings(
      action: SettingsAction.changeLanguage,

      updatedSettings: state.settings.copyWith(
        language: language,
      ),

      operation: () {
        return _repository.saveLanguage(
          language,
        );
      },
    );
  }

  // Change application theme.

  Future<void> changeTheme(
    SettingsTheme theme,
  ) async {
    if (!state.canChangeSettings ||
        state.theme == theme) {
      return;
    }

    await _saveSettings(
      action: SettingsAction.changeTheme,

      updatedSettings: state.settings.copyWith(
        theme: theme,
      ),

      operation: () {
        return _repository.saveTheme(
          theme,
        );
      },
    );
  }

  // Change application text size.

  Future<void> changeTextSize(
    SettingsTextSize textSize,
  ) async {
    if (!state.canChangeSettings ||
        state.textSize == textSize) {
      return;
    }

    await _saveSettings(
      action: SettingsAction.changeTextSize,

      updatedSettings: state.settings.copyWith(
        textSize: textSize,
      ),

      operation: () {
        return _repository.saveTextSize(
          textSize,
        );
      },
    );
  }

  // Shared settings saving operation.

  Future<void> _saveSettings({
    required SettingsAction action,

    required SettingsModel updatedSettings,

    required Future<void> Function() operation,
  }) async {
    if (isClosed || !state.canChangeSettings) {
      return;
    }

    emit(
      state
          .copyWith(
            clearAction: true,
          )
          .copyWith(
            saveStatus: SettingsSaveStatus.saving,

            action: action,
          ),
    );

    try {
      await operation();

      if (isClosed) return;

      emit(
        state.copyWith(
          settings: updatedSettings,

          saveStatus: SettingsSaveStatus.success,
        ),
      );
    } catch (_) {
      if (isClosed) return;

      emit(
        state.copyWith(
          saveStatus: SettingsSaveStatus.failure,
        ),
      );
    }
  }

  // Retry loading settings.

  Future<void> retryLoad() {
    return loadSettings();
  }

  // Clear completed action state.

  void clearAction() {
    if (isClosed || state.isSaving) {
      return;
    }

    emit(
      state.copyWith(
        clearAction: true,
      ),
    );
  }
}