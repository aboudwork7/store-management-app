import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/features/settings/data/models/settings_model.dart';
import 'package:store/features/settings/data/repositories/settings_repository.dart';

import 'package:store/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:store/features/settings/presentation/cubit/settings_state.dart';

class MockSettingsRepository extends Mock
    implements SettingsRepository {}

void main() {
  late MockSettingsRepository repository;
  late SettingsCubit cubit;

  const defaults = SettingsModel.defaults;

  const savedSettings = SettingsModel(
    language: SettingsLanguage.english,
    theme: SettingsTheme.dark,
    textSize: SettingsTextSize.large,
  );

  setUp(() {
    repository = MockSettingsRepository();
    cubit = SettingsCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  Future<void> loadDefaults() async {
    when(
      () => repository.loadSettings(),
    ).thenAnswer((_) async => defaults);

    await cubit.initialize();
  }

  group('SettingsCubit - Loading', () {
    // 1. Initial state.

    test('initial state contains default settings', () {
      expect(
        cubit.state,
        const SettingsState(),
      );

      expect(cubit.state.isInitial, isTrue);
      expect(cubit.state.languageCode, 'ar');
      expect(cubit.state.theme, SettingsTheme.system);
      expect(cubit.state.textScale, 1.0);
      expect(cubit.state.canChangeSettings, isFalse);
    });

    // 2. Successful initialization.

    test('initialize loads saved settings', () async {
      when(
        () => repository.loadSettings(),
      ).thenAnswer((_) async => savedSettings);

      final expectation = expectLater(
        cubit.stream,
        emitsInOrder([
          const SettingsState(
            loadStatus: SettingsLoadStatus.loading,
          ),
          const SettingsState(
            settings: savedSettings,
            loadStatus: SettingsLoadStatus.success,
          ),
        ]),
      );

      await cubit.initialize();

      await expectation;

      expect(cubit.state.languageCode, 'en');
      expect(cubit.state.theme, SettingsTheme.dark);
      expect(cubit.state.textScale, 1.15);
      expect(cubit.state.canChangeSettings, isTrue);
    });

    // 3. Loading failure.

    test('loadSettings handles repository failure', () async {
      when(
        () => repository.loadSettings(),
      ).thenThrow(
        StateError('Loading failed'),
      );

      await cubit.loadSettings();

      expect(cubit.state.isLoadFailure, isTrue);
      expect(cubit.state.settings, defaults);
      expect(cubit.state.canChangeSettings, isFalse);
    });

    // 4. Retry loading settings.

    test('retryLoad loads settings after failure', () async {
      when(
        () => repository.loadSettings(),
      ).thenThrow(
        StateError('Loading failed'),
      );

      await cubit.initialize();

      expect(cubit.state.isLoadFailure, isTrue);

      when(
        () => repository.loadSettings(),
      ).thenAnswer((_) async => savedSettings);

      await cubit.retryLoad();

      expect(cubit.state.isReady, isTrue);
      expect(cubit.state.settings, savedSettings);

      verify(
        () => repository.loadSettings(),
      ).called(2);
    });

    // 5. Prevent duplicate loading.

    test('prevents duplicate loading requests', () async {
      final completer = Completer<SettingsModel>();

      when(
        () => repository.loadSettings(),
      ).thenAnswer((_) => completer.future);

      final request = cubit.loadSettings();

      expect(cubit.state.isLoading, isTrue);

      await cubit.loadSettings();

      completer.complete(savedSettings);

      await request;

      expect(cubit.state.settings, savedSettings);

      verify(
        () => repository.loadSettings(),
      ).called(1);
    });

    // 6. Prevent changes before loading.

    test('prevents changes before initialization', () async {
      await cubit.changeLanguage(
        SettingsLanguage.english,
      );

      await cubit.changeTheme(
        SettingsTheme.dark,
      );

      await cubit.changeTextSize(
        SettingsTextSize.large,
      );

      expect(cubit.state.settings, defaults);

      verifyZeroInteractions(repository);
    });
  });

  group('SettingsCubit - Save settings', () {
    // 7. Change language.

    test('changes language successfully', () async {
      await loadDefaults();

      when(
        () => repository.saveLanguage(
          SettingsLanguage.english,
        ),
      ).thenAnswer((_) async {});

      await cubit.changeLanguage(
        SettingsLanguage.english,
      );

      expect(
        cubit.state.language,
        SettingsLanguage.english,
      );

      expect(cubit.state.languageCode, 'en');
      expect(cubit.state.isSaveSuccess, isTrue);

      expect(
        cubit.state.action,
        SettingsAction.changeLanguage,
      );

      verify(
        () => repository.saveLanguage(
          SettingsLanguage.english,
        ),
      ).called(1);
    });

    // 8. Change theme.

    test('changes theme successfully', () async {
      await loadDefaults();

      when(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      ).thenAnswer((_) async {});

      await cubit.changeTheme(
        SettingsTheme.dark,
      );

      expect(
        cubit.state.theme,
        SettingsTheme.dark,
      );

      expect(cubit.state.isSaveSuccess, isTrue);

      expect(
        cubit.state.action,
        SettingsAction.changeTheme,
      );

      verify(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      ).called(1);
    });

    // 9. Change text size.

    test('changes text size successfully', () async {
      await loadDefaults();

      when(
        () => repository.saveTextSize(
          SettingsTextSize.extraLarge,
        ),
      ).thenAnswer((_) async {});

      await cubit.changeTextSize(
        SettingsTextSize.extraLarge,
      );

      expect(
        cubit.state.textSize,
        SettingsTextSize.extraLarge,
      );

      expect(cubit.state.textScale, 1.30);
      expect(cubit.state.isSaveSuccess, isTrue);

      expect(
        cubit.state.action,
        SettingsAction.changeTextSize,
      );

      verify(
        () => repository.saveTextSize(
          SettingsTextSize.extraLarge,
        ),
      ).called(1);
    });

    // 10. Ignore unchanged values.

    test('does not save unchanged settings', () async {
      await loadDefaults();

      await cubit.changeLanguage(
        SettingsLanguage.arabic,
      );

      await cubit.changeTheme(
        SettingsTheme.system,
      );

      await cubit.changeTextSize(
        SettingsTextSize.normal,
      );

      expect(cubit.state.settings, defaults);

      expect(
        cubit.state.saveStatus,
        SettingsSaveStatus.idle,
      );

      verifyNever(
        () => repository.saveLanguage(
          SettingsLanguage.arabic,
        ),
      );

      verifyNever(
        () => repository.saveTheme(
          SettingsTheme.system,
        ),
      );

      verifyNever(
        () => repository.saveTextSize(
          SettingsTextSize.normal,
        ),
      );
    });

    // 11. Preserve settings when saving fails.

    test('preserves previous settings on save failure', () async {
      await loadDefaults();

      when(
        () => repository.saveLanguage(
          SettingsLanguage.english,
        ),
      ).thenThrow(
        StateError('Saving failed'),
      );

      await cubit.changeLanguage(
        SettingsLanguage.english,
      );

      expect(cubit.state.settings, defaults);
      expect(cubit.state.isSaveFailure, isTrue);

      expect(
        cubit.state.action,
        SettingsAction.changeLanguage,
      );
    });

    // 12. Retry failed save operation.

    test('can save again after failure', () async {
      await loadDefaults();

      when(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      ).thenThrow(
        StateError('Saving failed'),
      );

      await cubit.changeTheme(
        SettingsTheme.dark,
      );

      expect(cubit.state.isSaveFailure, isTrue);

      when(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      ).thenAnswer((_) async {});

      await cubit.changeTheme(
        SettingsTheme.dark,
      );

      expect(cubit.state.isSaveSuccess, isTrue);
      expect(cubit.state.theme, SettingsTheme.dark);
    });

    // 13. Prevent concurrent settings changes.

    test('prevents concurrent save operations', () async {
      await loadDefaults();

      final completer = Completer<void>();

      when(
        () => repository.saveLanguage(
          SettingsLanguage.english,
        ),
      ).thenAnswer((_) => completer.future);

      final request = cubit.changeLanguage(
        SettingsLanguage.english,
      );

      expect(cubit.state.isSaving, isTrue);

      expect(
        cubit.state.isChangingLanguage,
        isTrue,
      );

      expect(
        cubit.state.language,
        SettingsLanguage.arabic,
      );

      await cubit.changeTheme(
        SettingsTheme.dark,
      );

      await cubit.changeTextSize(
        SettingsTextSize.large,
      );

      verifyNever(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      );

      verifyNever(
        () => repository.saveTextSize(
          SettingsTextSize.large,
        ),
      );

      completer.complete();

      await request;

      expect(cubit.state.isSaveSuccess, isTrue);
      expect(cubit.state.languageCode, 'en');
      expect(cubit.state.theme, SettingsTheme.system);
      expect(cubit.state.textSize, SettingsTextSize.normal);
    });

    // 14. Prevent loading while saving.

    test('prevents loading settings during saving', () async {
      await loadDefaults();

      final completer = Completer<void>();

      when(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      ).thenAnswer((_) => completer.future);

      final request = cubit.changeTheme(
        SettingsTheme.dark,
      );

      await cubit.loadSettings();

      verify(
        () => repository.loadSettings(),
      ).called(1);

      completer.complete();

      await request;

      expect(cubit.state.theme, SettingsTheme.dark);
    });
  });

  group('SettingsCubit - Action and lifecycle', () {
    // 15. Clear completed action.

    test('clearAction resets save status and action', () async {
      await loadDefaults();

      when(
        () => repository.saveLanguage(
          SettingsLanguage.english,
        ),
      ).thenAnswer((_) async {});

      await cubit.changeLanguage(
        SettingsLanguage.english,
      );

      cubit.clearAction();

      expect(
        cubit.state.saveStatus,
        SettingsSaveStatus.idle,
      );

      expect(cubit.state.action, isNull);
      expect(cubit.state.languageCode, 'en');
    });

    // 16. Prevent clearing an active action.

    test('clearAction does nothing while saving', () async {
      await loadDefaults();

      final completer = Completer<void>();

      when(
        () => repository.saveTheme(
          SettingsTheme.dark,
        ),
      ).thenAnswer((_) => completer.future);

      final request = cubit.changeTheme(
        SettingsTheme.dark,
      );

      cubit.clearAction();

      expect(cubit.state.isSaving, isTrue);

      expect(
        cubit.state.action,
        SettingsAction.changeTheme,
      );

      completer.complete();

      await request;

      expect(cubit.state.isSaveSuccess, isTrue);
    });

    // 17. Close while loading settings.

    test('ignores loading result after close', () async {
      final completer = Completer<SettingsModel>();

      when(
        () => repository.loadSettings(),
      ).thenAnswer((_) => completer.future);

      final request = cubit.loadSettings();

      await cubit.close();

      completer.complete(savedSettings);

      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.isLoading, isTrue);
    });

    // 18. Close while saving settings.

    test('ignores saving result after close', () async {
      await loadDefaults();

      final completer = Completer<void>();

      when(
        () => repository.saveLanguage(
          SettingsLanguage.english,
        ),
      ).thenAnswer((_) => completer.future);

      final request = cubit.changeLanguage(
        SettingsLanguage.english,
      );

      await cubit.close();

      completer.complete();

      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.isSaving, isTrue);
      expect(cubit.state.languageCode, 'ar');
    });
  });
}