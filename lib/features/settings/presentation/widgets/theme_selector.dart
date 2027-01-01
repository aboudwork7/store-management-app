import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_localizations.dart';

import '../../data/models/settings_model.dart';

import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

class ThemeSelector extends StatelessWidget {
  const ThemeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final cubit = context.read<SettingsCubit>();

        return Card(
          child: Column(
            children: [
              // Theme section title.

              ListTile(
                leading: const Icon(
                  Icons.palette_outlined,
                ),

                title: Text(
                  l10n.settingsTheme,

                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                trailing: state.isChangingTheme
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

              // System theme.

              _ThemeOption(
                label: l10n.settingsThemeSystem,

                icon: Icons.settings_brightness_outlined,

                selected:
                    state.theme == SettingsTheme.system,

                enabled: state.canChangeSettings,

                onTap: () {
                  cubit.changeTheme(
                    SettingsTheme.system,
                  );
                },
              ),

              // Light theme.

              _ThemeOption(
                label: l10n.settingsThemeLight,

                icon: Icons.light_mode_outlined,

                selected:
                    state.theme == SettingsTheme.light,

                enabled: state.canChangeSettings,

                onTap: () {
                  cubit.changeTheme(
                    SettingsTheme.light,
                  );
                },
              ),

              // Dark theme.

              _ThemeOption(
                label: l10n.settingsThemeDark,

                icon: Icons.dark_mode_outlined,

                selected:
                    state.theme == SettingsTheme.dark,

                enabled: state.canChangeSettings,

                onTap: () {
                  cubit.changeTheme(
                    SettingsTheme.dark,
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

// Single theme option.

class _ThemeOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.label,
    required this.icon,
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

      leading: Icon(icon),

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