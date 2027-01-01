import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:mocktail/mocktail.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/settings/data/models/settings_model.dart';
import 'package:store/features/settings/data/repositories/settings_repository.dart';

import 'package:store/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:store/features/settings/presentation/cubit/settings_state.dart';

import 'package:store/features/settings/presentation/screens/settings_screen.dart';

import 'package:store/features/settings/presentation/widgets/language_selector.dart';
import 'package:store/features/settings/presentation/widgets/theme_selector.dart';
import 'package:store/features/settings/presentation/widgets/text_size_selector.dart';

class MockSettingsRepository extends Mock
    implements SettingsRepository {}

void main() {
  late MockSettingsRepository repository;
  late SettingsCubit cubit;

  setUp(() {
    repository = MockSettingsRepository();

    when(
      () => repository.loadSettings(),
    ).thenAnswer(
      (_) async => SettingsModel.defaults,
    );

    cubit = SettingsCubit(repository);
  });

  tearDown(() async {
    await cubit.close();
  });

  // Build settings screen.

  Future<void> pumpSettings(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    bool initialize = true,
  }) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (initialize) {
      await cubit.initialize();
    }

    await tester.pumpWidget(
      BlocProvider<SettingsCubit>.value(
        value: cubit,

        child: MaterialApp(
          debugShowCheckedModeBanner: false,

          locale: locale,

          localizationsDelegates:
              AppLocalizations.localizationsDelegates,

          supportedLocales:
              AppLocalizations.supportedLocales,

          routes: {
            AppRoutes.about: (_) => const Scaffold(
                  body: Center(
                    child: Text('About test destination'),
                  ),
                ),
          },

          home: const SettingsScreen(),
        ),
      ),
    );

    // Avoid settling an active loading indicator.

    await tester.pump();
  }

  // Get current localization.

  AppLocalizations localizations(
    WidgetTester tester,
  ) {
    return AppLocalizations.of(
      tester.element(
        find.byType(SettingsScreen),
      ),
    );
  }

  // Retrieve option tile.

  ListTile optionTile(
    WidgetTester tester,
    String label,
  ) {
    return tester.widget<ListTile>(
      find.widgetWithText(
        ListTile,
        label,
      ),
    );
  }

  // Select an option.

  Future<void> tapOption(
    WidgetTester tester,
    String label,
  ) async {
    final finder = find.widgetWithText(
      ListTile,
      label,
    );

    await tester.ensureVisible(finder);

    await tester.tap(finder);

    await tester.pump();
    await tester.pump();
  }

  // Get theme label.

  String themeLabel(
    AppLocalizations l10n,
    SettingsTheme theme,
  ) {
    return switch (theme) {
      SettingsTheme.system =>
        l10n.settingsThemeSystem,

      SettingsTheme.light =>
        l10n.settingsThemeLight,

      SettingsTheme.dark =>
        l10n.settingsThemeDark,
    };
  }

  // Get text size label.

  String sizeLabel(
    AppLocalizations l10n,
    SettingsTextSize size,
  ) {
    return switch (size) {
      SettingsTextSize.small =>
        l10n.settingsTextSizeSmall,

      SettingsTextSize.normal =>
        l10n.settingsTextSizeNormal,

      SettingsTextSize.large =>
        l10n.settingsTextSizeLarge,

      SettingsTextSize.extraLarge =>
        l10n.settingsTextSizeExtraLarge,
    };
  }

  group('SettingsScreen - Loading', () {
    // 1. Initial loading state.

    testWidgets(
      'displays loading indicator in initial state',
      (tester) async {
        await pumpSettings(
          tester,
          initialize: false,
        );

        expect(
          cubit.state.isInitial,
          isTrue,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        expect(
          find.byType(LanguageSelector),
          findsNothing,
        );

        expect(
          find.byType(ThemeSelector),
          findsNothing,
        );

        expect(
          find.byType(TextSizeSelector),
          findsNothing,
        );
      },
    );

    // 2. Active settings loading.

    testWidgets(
      'displays content after settings finish loading',
      (tester) async {
        final completer = Completer<SettingsModel>();

        when(
          () => repository.loadSettings(),
        ).thenAnswer(
          (_) => completer.future,
        );

        final request = cubit.initialize();

        await pumpSettings(
          tester,
          initialize: false,
        );

        expect(
          cubit.state.isLoading,
          isTrue,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        completer.complete(SettingsModel.defaults);

        await tester.pump();

        await request;

        await tester.pumpAndSettle();

        expect(
          cubit.state.isReady,
          isTrue,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsNothing,
        );

        expect(
          find.byType(LanguageSelector),
          findsOneWidget,
        );

        expect(
          find.byType(ThemeSelector),
          findsOneWidget,
        );

        expect(
          find.byType(TextSizeSelector),
          findsOneWidget,
        );
      },
    );

    // 3. Default settings.

    testWidgets(
      'displays default settings values',
      (tester) async {
        await pumpSettings(tester);

        final l10n = localizations(tester);

        expect(
          optionTile(
            tester,
            'العربية',
          ).selected,
          isTrue,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsThemeSystem,
          ).selected,
          isTrue,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsTextSizeNormal,
          ).selected,
          isTrue,
        );
      },
    );

    // 4. Previously saved settings.

    testWidgets(
      'displays previously saved settings values',
      (tester) async {
        when(
          () => repository.loadSettings(),
        ).thenAnswer(
          (_) async => const SettingsModel(
            language: SettingsLanguage.english,
            theme: SettingsTheme.dark,
            textSize: SettingsTextSize.large,
          ),
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        expect(
          optionTile(
            tester,
            'English',
          ).selected,
          isTrue,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsThemeDark,
          ).selected,
          isTrue,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsTextSizeLarge,
          ).selected,
          isTrue,
        );
      },
    );

    // 5. Arabic localization.

    testWidgets(
      'displays Arabic settings with RTL direction',
      (tester) async {
        await pumpSettings(
          tester,
          locale: const Locale('ar'),
        );

        final l10n = localizations(tester);

        expect(
          find.text(l10n.settings),
          findsOneWidget,
        );

        expect(
          find.text(l10n.settingsLanguage),
          findsOneWidget,
        );

        expect(
          find.text(l10n.settingsTheme),
          findsOneWidget,
        );

        expect(
          find.text(l10n.settingsTextSize),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(
              find.byType(SettingsScreen),
            ),
          ),
          TextDirection.rtl,
        );
      },
    );

    // 6. Text sizes and preview.

    testWidgets(
      'displays all text size percentages and preview',
      (tester) async {
        await pumpSettings(tester);

        final l10n = localizations(tester);

        final formatter = NumberFormat.percentPattern(
          l10n.localeName,
        );

        for (final size in SettingsTextSize.values) {
          final label = sizeLabel(l10n, size);

          final tile = find.widgetWithText(
            ListTile,
            label,
          );

          expect(
            tile,
            findsOneWidget,
          );

          expect(
            find.descendant(
              of: tile,
              matching: find.text(
                formatter.format(size.scale),
              ),
            ),
            findsOneWidget,
          );
        }

        expect(
          find.text(l10n.settingsTextPreview),
          findsOneWidget,
        );
      },
    );

    // 7. Loading failure.

    testWidgets(
      'displays error card and disables settings on failure',
      (tester) async {
        when(
          () => repository.loadSettings(),
        ).thenThrow(
          StateError('Loading failed'),
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        expect(
          cubit.state.isLoadFailure,
          isTrue,
        );

        expect(
          find.text(l10n.settingsLoadFailed),
          findsOneWidget,
        );

        expect(
          find.text(l10n.retry),
          findsOneWidget,
        );

        expect(
          optionTile(
            tester,
            'English',
          ).enabled,
          isFalse,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsThemeDark,
          ).enabled,
          isFalse,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsTextSizeLarge,
          ).enabled,
          isFalse,
        );
      },
    );

    // 8. Retry loading settings.

    testWidgets(
      'reloads settings when retry is selected',
      (tester) async {
        when(
          () => repository.loadSettings(),
        ).thenThrow(
          StateError('Loading failed'),
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        when(
          () => repository.loadSettings(),
        ).thenAnswer(
          (_) async => SettingsModel.defaults,
        );

        await tester.tap(
          find.text(l10n.retry),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.isReady,
          isTrue,
        );

        expect(
          find.text(l10n.settingsLoadFailed),
          findsNothing,
        );

        expect(
          optionTile(
            tester,
            'English',
          ).enabled,
          isTrue,
        );

        verify(
          () => repository.loadSettings(),
        ).called(2);
      },
    );
  });

  group('SettingsScreen - Language selection', () {
    // 9. Change language.

    testWidgets(
      'changes selected language to English',
      (tester) async {
        when(
          () => repository.saveLanguage(
            SettingsLanguage.english,
          ),
        ).thenAnswer((_) async {});

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          'English',
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.language,
          SettingsLanguage.english,
        );

        expect(
          optionTile(
            tester,
            'English',
          ).selected,
          isTrue,
        );

        expect(
          find.text(l10n.settingsSaved),
          findsOneWidget,
        );

        verify(
          () => repository.saveLanguage(
            SettingsLanguage.english,
          ),
        ).called(1);
      },
    );

    // 10. Already selected language.

    testWidgets(
      'does not save an already selected language',
      (tester) async {
        await pumpSettings(tester);

        expect(
          optionTile(
            tester,
            'العربية',
          ).onTap,
          isNull,
        );

        await tester.tap(
          find.text('العربية'),
          warnIfMissed: false,
        );

        await tester.pump();

        verifyNever(
          () => repository.saveLanguage(
            SettingsLanguage.arabic,
          ),
        );
      },
    );
  });

  group('SettingsScreen - Theme selection', () {
    // 11-13. Test all supported theme modes.

    for (final targetTheme in SettingsTheme.values) {
      testWidgets(
        'changes theme to ${targetTheme.name}',
        (tester) async {
          final initialTheme =
              targetTheme == SettingsTheme.system
                  ? SettingsTheme.dark
                  : SettingsTheme.system;

          when(
            () => repository.loadSettings(),
          ).thenAnswer(
            (_) async => SettingsModel(
              theme: initialTheme,
            ),
          );

          when(
            () => repository.saveTheme(targetTheme),
          ).thenAnswer((_) async {});

          await pumpSettings(tester);

          final l10n = localizations(tester);

          final label = themeLabel(
            l10n,
            targetTheme,
          );

          await tapOption(
            tester,
            label,
          );

          await tester.pumpAndSettle();

          expect(
            cubit.state.theme,
            targetTheme,
          );

          expect(
            optionTile(
              tester,
              label,
            ).selected,
            isTrue,
          );

          expect(
            find.text(l10n.settingsSaved),
            findsOneWidget,
          );

          verify(
            () => repository.saveTheme(targetTheme),
          ).called(1);
        },
      );
    }
  });

  group('SettingsScreen - Text size selection', () {
    // 14-17. Test all supported text sizes.

    for (final targetSize in SettingsTextSize.values) {
      testWidgets(
        'changes text size to ${targetSize.name}',
        (tester) async {
          final initialSize =
              targetSize == SettingsTextSize.normal
                  ? SettingsTextSize.large
                  : SettingsTextSize.normal;

          when(
            () => repository.loadSettings(),
          ).thenAnswer(
            (_) async => SettingsModel(
              textSize: initialSize,
            ),
          );

          when(
            () => repository.saveTextSize(
              targetSize,
            ),
          ).thenAnswer((_) async {});

          await pumpSettings(tester);

          final l10n = localizations(tester);

          final label = sizeLabel(
            l10n,
            targetSize,
          );

          await tapOption(
            tester,
            label,
          );

          await tester.pumpAndSettle();

          expect(
            cubit.state.textSize,
            targetSize,
          );

          expect(
            cubit.state.textScale,
            targetSize.scale,
          );

          expect(
            optionTile(
              tester,
              label,
            ).selected,
            isTrue,
          );

          verify(
            () => repository.saveTextSize(
              targetSize,
            ),
          ).called(1);
        },
      );
    }
  });

  group('SettingsScreen - Saving states', () {
    // 18. Language saving.

    testWidgets(
      'disables settings and navigation while saving language',
      (tester) async {
        final completer = Completer<void>();

        when(
          () => repository.saveLanguage(
            SettingsLanguage.english,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          'English',
        );

        expect(
          cubit.state.isSaving,
          isTrue,
        );

        expect(
          find.descendant(
            of: find.byType(LanguageSelector),
            matching: find.byType(
              CircularProgressIndicator,
            ),
          ),
          findsOneWidget,
        );

        final labels = [
          'العربية',
          'English',
          l10n.settingsThemeSystem,
          l10n.settingsThemeLight,
          l10n.settingsThemeDark,
          l10n.settingsTextSizeSmall,
          l10n.settingsTextSizeNormal,
          l10n.settingsTextSizeLarge,
          l10n.settingsTextSizeExtraLarge,
          l10n.settingsAbout,
        ];

        for (final label in labels) {
          final tile = optionTile(
            tester,
            label,
          );

          expect(tile.enabled, isFalse);
          expect(tile.onTap, isNull);
        }

        final popScope =
            tester.widget<PopScope<dynamic>>(
          find.byType(PopScope<dynamic>),
        );

        expect(
          popScope.canPop,
          isFalse,
        );

        completer.complete();

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.isSaving,
          isFalse,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsThemeDark,
          ).enabled,
          isTrue,
        );

        expect(
          tester.widget<PopScope<dynamic>>(
            find.byType(PopScope<dynamic>),
          ).canPop,
          isTrue,
        );
      },
    );

    // 19. Theme saving indicator.

    testWidgets(
      'displays loading indicator while saving theme',
      (tester) async {
        final completer = Completer<void>();

        when(
          () => repository.saveTheme(
            SettingsTheme.dark,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          l10n.settingsThemeDark,
        );

        expect(
          cubit.state.isChangingTheme,
          isTrue,
        );

        expect(
          find.descendant(
            of: find.byType(ThemeSelector),
            matching: find.byType(
              CircularProgressIndicator,
            ),
          ),
          findsOneWidget,
        );

        completer.complete();

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.theme,
          SettingsTheme.dark,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsNothing,
        );
      },
    );

    // 20. Text size saving indicator.

    testWidgets(
      'displays loading indicator while saving text size',
      (tester) async {
        final completer = Completer<void>();

        when(
          () => repository.saveTextSize(
            SettingsTextSize.large,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          l10n.settingsTextSizeLarge,
        );

        expect(
          cubit.state.isChangingTextSize,
          isTrue,
        );

        expect(
          find.descendant(
            of: find.byType(TextSizeSelector),
            matching: find.byType(
              CircularProgressIndicator,
            ),
          ),
          findsOneWidget,
        );

        completer.complete();

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.textSize,
          SettingsTextSize.large,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsNothing,
        );
      },
    );
  });

  group('SettingsScreen - Saving failures', () {
    // 21. Language saving failure.

    testWidgets(
      'retains previous language when saving fails',
      (tester) async {
        when(
          () => repository.saveLanguage(
            SettingsLanguage.english,
          ),
        ).thenThrow(
          StateError('Save failed'),
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          'English',
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.language,
          SettingsLanguage.arabic,
        );

        expect(
          find.text(l10n.settingsSaveFailed),
          findsOneWidget,
        );

        expect(
          optionTile(
            tester,
            'English',
          ).enabled,
          isTrue,
        );

        expect(
          cubit.state.saveStatus,
          SettingsSaveStatus.idle,
        );
      },
    );

    // 22. Theme saving failure.

    testWidgets(
      'retains previous theme when saving fails',
      (tester) async {
        when(
          () => repository.saveTheme(
            SettingsTheme.dark,
          ),
        ).thenThrow(
          StateError('Save failed'),
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          l10n.settingsThemeDark,
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.theme,
          SettingsTheme.system,
        );

        expect(
          find.text(l10n.settingsSaveFailed),
          findsOneWidget,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsThemeDark,
          ).enabled,
          isTrue,
        );
      },
    );

    // 23. Text size saving failure.

    testWidgets(
      'retains previous text size when saving fails',
      (tester) async {
        when(
          () => repository.saveTextSize(
            SettingsTextSize.large,
          ),
        ).thenThrow(
          StateError('Save failed'),
        );

        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          l10n.settingsTextSizeLarge,
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.textSize,
          SettingsTextSize.normal,
        );

        expect(
          find.text(l10n.settingsSaveFailed),
          findsOneWidget,
        );

        expect(
          optionTile(
            tester,
            l10n.settingsTextSizeLarge,
          ).enabled,
          isTrue,
        );
      },
    );
  });

  group('SettingsScreen - Navigation', () {
    // 24. Navigate to about page.

    testWidgets(
      'navigates to about application route',
      (tester) async {
        await pumpSettings(tester);

        final l10n = localizations(tester);

        await tapOption(
          tester,
          l10n.settingsAbout,
        );

        await tester.pumpAndSettle();

        expect(
          find.text('About test destination'),
          findsOneWidget,
        );

        expect(
          find.byType(SettingsScreen),
          findsNothing,
        );
      },
    );
  });
}