import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_localizations.dart';

import '../../data/models/settings_model.dart';

import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

class LanguageSelector extends StatelessWidget {
  const LanguageSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final cubit = context.read<SettingsCubit>();

        return Card(
          child: Column(
            children: [
              // Language section title.

              ListTile(
                leading: const Icon(
                  Icons.language_rounded,
                ),

                title: Text(
                  l10n.settingsLanguage,

                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                trailing: state.isChangingLanguage
                    ? const SizedBox(
                        width: 22,
                        height: 22,

                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : null,
              ),

              const Divider(height: 1),

              // Arabic language.

              _LanguageOption(
                label: 'العربية',

                selected:
                    state.language ==
                    SettingsLanguage.arabic,

                enabled: state.canChangeSettings,

                onTap: () {
                  cubit.changeLanguage(
                    SettingsLanguage.arabic,
                  );
                },
              ),

              // English language.

              _LanguageOption(
                label: 'English',

                selected:
                    state.language ==
                    SettingsLanguage.english,

                enabled: state.canChangeSettings,

                onTap: () {
                  cubit.changeLanguage(
                    SettingsLanguage.english,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// Single language option.

class _LanguageOption extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _LanguageOption({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListTile(
      enabled: enabled,

      selected: selected,

      selectedColor: colors.primary,

      title: Text(label),

      trailing: Icon(
        selected
            ? Icons.radio_button_checked
            : Icons.radio_button_unchecked,

        color: selected
            ? colors.primary
            : colors.onSurfaceVariant,
      ),

      onTap: enabled && !selected
          ? onTap
          : null,
    );
  }
}