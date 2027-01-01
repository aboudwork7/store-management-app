import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:store/app/app.dart';

import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';

import 'package:store/features/settings/data/models/settings_model.dart';
import 'package:store/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:store/features/settings/presentation/cubit/settings_state.dart';

import 'package:store/l10n/app_localizations.dart';

class MockAuthCubit extends MockCubit<AuthState>
    implements AuthCubit {}

class MockSettingsCubit extends MockCubit<SettingsState>
    implements SettingsCubit {}

void main() {
  Future<void> pumpStoreApp(
    WidgetTester tester,
    SettingsLanguage language,
  ) async {
    final authCubit = MockAuthCubit();

    final settingsCubit = MockSettingsCubit();

    whenListen(
      authCubit,
      const Stream<AuthState>.empty(),
      initialState: const AuthInitial(),
    );

    final settings = SettingsModel(
      language: language,
      theme: SettingsTheme.system,
      textSize: SettingsTextSize.normal,
    );

    whenListen(
      settingsCubit,
      const Stream<SettingsState>.empty(),
      initialState: SettingsState(
        settings: settings,
        loadStatus: SettingsLoadStatus.success,
      ),
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>.value(
            value: authCubit,
          ),
          BlocProvider<SettingsCubit>.value(
            value: settingsCubit,
          ),
        ],
        child: const StoreApp(),
      ),
    );

    await tester.pump();
  }

  // Arabic localization

  testWidgets(
    'Arabic localization and RTL',
    (tester) async {
      await pumpStoreApp(
        tester,
        SettingsLanguage.arabic,
      );

      final context = tester.element(
        find.byType(Navigator).first,
      );

      final l10n = AppLocalizations.of(context);

      expect(
        Localizations.localeOf(context).languageCode,
        'ar',
      );

      expect(
        l10n.welcomeMessage,
        'مرحبًا بك في تطبيق إدارة المتجر',
      );

      expect(
        Directionality.of(context),
        TextDirection.rtl,
      );
    },
  );

  // English localization

  testWidgets(
    'English localization and LTR',
    (tester) async {
      await pumpStoreApp(
        tester,
        SettingsLanguage.english,
      );

      final context = tester.element(
        find.byType(Navigator).first,
      );

      final l10n = AppLocalizations.of(context);

      expect(
        Localizations.localeOf(context).languageCode,
        'en',
      );

      expect(
        l10n.welcomeMessage,
        'Welcome to Store Management',
      );

      expect(
        Directionality.of(context),
        TextDirection.ltr,
      );
    },
  );
}