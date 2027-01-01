import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../../l10n/app_localizations.dart';

import '../../data/models/settings_model.dart';

import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

class TextSizeSelector extends StatelessWidget {
  const TextSizeSelector({super.key});

  String _getSizeLabel(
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final formatter = NumberFormat.percentPattern(
      l10n.localeName,
    );

    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final cubit = context.read<SettingsCubit>();

        return Card(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,

            children: [
              // Text size section title.

              ListTile(
                leading: const Icon(
                  Icons.text_fields_rounded,
                ),

                title: Text(
                  l10n.settingsTextSize,

                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                trailing: state.isChangingTextSize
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

              // Text size options.

              for (final size in SettingsTextSize.values)
                ListTile(
                  enabled: state.canChangeSettings,

                  selected: state.textSize == size,

                  selectedColor: colors.primary,

                  title: Text(
                    _getSizeLabel(l10n, size),
                  ),

                  subtitle: Text(
                    formatter.format(size.scale),
                  ),

                  trailing: Icon(
                    state.textSize == size
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,

                    color: state.textSize == size
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),

                  onTap: state.canChangeSettings &&
                          state.textSize != size
                      ? () {
                          cubit.changeTextSize(size);
                        }
                      : null,
                ),

              const Divider(height: 1),

              // Text preview.

              Padding(
                padding: const EdgeInsets.all(16),

                child: Container(
                  padding: const EdgeInsets.all(16),

                  decoration: BoxDecoration(
                    color:
                        colors.surfaceContainerHighest,

                    borderRadius:
                        BorderRadius.circular(12),
                  ),

                  child: Text(
                    l10n.settingsTextPreview,

                    textAlign: TextAlign.center,

                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}