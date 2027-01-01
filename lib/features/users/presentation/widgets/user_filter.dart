import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../data/datasources/users_remote_datasource.dart';
import 'user_card.dart';

class UserFilter extends StatelessWidget {
  final String selectedGender;
  final String selectedRole;
  final UserSort selectedSort;

  final ValueChanged<String> onGenderChanged;
  final ValueChanged<String> onRoleChanged;
  final ValueChanged<UserSort> onSortChanged;

  final bool enabled;

  const UserFilter({
    super.key,
    required this.selectedGender,
    required this.selectedRole,
    required this.selectedSort,
    required this.onGenderChanged,
    required this.onRoleChanged,
    required this.onSortChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final genderFilter = _buildDropdown<String>(
      label: l10n.userGender,
      value: selectedGender,
      items: {
        '': l10n.allUserGenders,
        'male': userGenderLabel(l10n, 'male'),
        'female': userGenderLabel(l10n, 'female'),
      },
      onChanged: onGenderChanged,
    );

    final roleFilter = _buildDropdown<String>(
      label: l10n.userRole,
      value: selectedRole,
      items: {
        '': l10n.allUserRoles,
        'admin': userRoleLabel(l10n, 'admin'),
        'moderator': userRoleLabel(l10n, 'moderator'),
        'user': userRoleLabel(l10n, 'user'),
      },
      onChanged: onRoleChanged,
    );

    final sortFilter = _buildDropdown<UserSort>(
      label: l10n.userSort,
      value: selectedSort,
      items: {
        UserSort.none: l10n.sortDefault,
        UserSort.nameAsc: l10n.sortNameAsc,
        UserSort.nameDesc: l10n.sortNameDesc,
        UserSort.ageAsc: l10n.sortAgeAsc,
        UserSort.ageDesc: l10n.sortAgeDesc,
      },
      onChanged: onSortChanged,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 660) {
          return Row(
            children: [
              Expanded(child: genderFilter),

              const SizedBox(width: 12),

              Expanded(child: roleFilter),

              const SizedBox(width: 12),

              Expanded(child: sortFilter),
            ],
          );
        }

        if (constraints.maxWidth >= 320) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: genderFilter),

                  const SizedBox(width: 12),

                  Expanded(child: roleFilter),
                ],
              ),

              const SizedBox(height: 12),

              sortFilter,
            ],
          );
        }

        return Column(
          children: [
            genderFilter,

            const SizedBox(height: 12),

            roleFilter,

            const SizedBox(height: 12),

            sortFilter,
          ],
        );
      },
    );
  }

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required Map<T, String> items,
    required ValueChanged<T> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        enabled: enabled,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: items.containsKey(value)
              ? value
              : items.keys.first,
          isDense: true,
          isExpanded: true,
          items: items.entries.map((entry) {
            return DropdownMenuItem<T>(
              value: entry.key,
              child: Text(
                entry.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: enabled
              ? (selected) {
                  if (selected != null) {
                    onChanged(selected);
                  }
                }
              : null,
        ),
      ),
    );
  }
}