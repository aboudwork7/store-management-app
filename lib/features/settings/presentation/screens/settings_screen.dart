import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/l10n/app_localizations.dart';

import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

import '../widgets/language_selector.dart';
import '../widgets/theme_selector.dart';
import '../widgets/text_size_selector.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // Display settings feedback.

  void _showMessage(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,

            style: TextStyle(
              color: isError
                  ? colors.onError
                  : colors.onInverseSurface,
            ),
          ),

          backgroundColor: isError
              ? colors.error
              : colors.inverseSurface,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<
        SettingsCubit,
        SettingsState>(
      listenWhen: (previous, current) {
        return previous.saveStatus !=
            current.saveStatus;
      },

      listener: (context, state) {
        final l10n = AppLocalizations.of(context);

        final cubit =
            context.read<SettingsCubit>();

        if (state.isSaveSuccess) {
          _showMessage(
            context,
            l10n.settingsSaved,
          );

          cubit.clearAction();
        }

        if (state.isSaveFailure) {
          _showMessage(
            context,
            l10n.settingsSaveFailed,
            isError: true,
          );

          cubit.clearAction();
        }
      },

      builder: (context, state) {
        return PopScope<dynamic>(
          canPop: !state.isSaving,

          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.settings),
            ),

            body: _buildBody(
              context,
              state,
            ),
          ),
        );
      },
    );
  }

  // Build settings content.

  Widget _buildBody(
    BuildContext context,
    SettingsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    if (state.isInitial || state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 700,
          ),

          child: ListView(
            padding: const EdgeInsets.all(16),

            children: [
              // Settings load failure.

              if (state.isLoadFailure) ...[
                _buildErrorCard(context),

                const SizedBox(height: 16),
              ],

              // Language settings.

              const LanguageSelector(),

              const SizedBox(height: 16),

              // Theme settings.

              const ThemeSelector(),

              const SizedBox(height: 16),

              // Text size settings.

              const TextSizeSelector(),

              const SizedBox(height: 20),

              // About application.

              Card(
                child: ListTile(
                  enabled: !state.isSaving,

                  leading: const Icon(
                    Icons.info_outline_rounded,
                  ),

                  title: Text(
                    l10n.settingsAbout,
                  ),

                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                  ),

                  onTap: state.isSaving
                      ? null
                      : () {
                          Navigator.pushNamed<dynamic>(
                            context,
                            AppRoutes.about,
                          );
                        },
                ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // Settings error card.

  Widget _buildErrorCard(
    BuildContext context,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Card(
      color: colors.errorContainer,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          children: [
            Icon(
              Icons.error_outline,

              size: 42,

              color: colors.onErrorContainer,
            ),

            const SizedBox(height: 12),

            Text(
              l10n.settingsLoadFailed,

              textAlign: TextAlign.center,

              style: TextStyle(
                color: colors.onErrorContainer,
              ),
            ),

            const SizedBox(height: 12),

            FilledButton.icon(
              onPressed: () {
                context
                    .read<SettingsCubit>()
                    .retryLoad();
              },

              icon: const Icon(
                Icons.refresh,
              ),

              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}