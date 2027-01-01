import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../../l10n/app_localizations.dart';
import '../../data/models/user_model.dart';
import 'user_card.dart';

class UserInformation extends StatelessWidget {
  final UserModel user;

  const UserInformation({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toString();

    final age = user.age == null
        ? ''
        : NumberFormat.decimalPattern(locale)
            .format(user.age);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _buildAvatar(context),

                const SizedBox(height: 16),

                Text(
                  user.fullName,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  userRoleLabel(l10n, user.role),
                  style: theme.textTheme.titleMedium
                      ?.copyWith(
                    color: colors.primary,
                  ),
                ),

                if (user.isLocal) ...[
                  const SizedBox(height: 8),

                  Text(
                    l10n.userLocalOnly,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        _buildSection(
          context,
          title: l10n.userPersonalInformation,
          fields: [
            _InformationField(
              l10n.username,
              user.username,
            ),
            _InformationField(
              l10n.userAge,
              age,
            ),
            _InformationField(
              l10n.userGender,
              userGenderLabel(l10n, user.gender),
            ),
          ],
        ),

        _buildSection(
          context,
          title: l10n.userContactInformation,
          fields: [
            _InformationField(
              l10n.userEmail,
              user.email,
              direction: TextDirection.ltr,
            ),
            _InformationField(
              l10n.userPhone,
              user.phone,
              direction: TextDirection.ltr,
            ),
          ],
        ),

        _buildSection(
          context,
          title: l10n.userAddress,
          fields: [
            _InformationField(
              l10n.userStreet,
              user.address.street,
            ),
            _InformationField(
              l10n.userCity,
              user.address.city,
            ),
            _InformationField(
              l10n.userStateRegion,
              user.address.state,
            ),
            _InformationField(
              l10n.userPostalCode,
              user.address.postalCode,
            ),
            _InformationField(
              l10n.userCountry,
              user.address.country,
            ),
          ],
        ),

        _buildSection(
          context,
          title: l10n.userWorkInformation,
          fields: [
            _InformationField(
              l10n.userCompany,
              user.companyName,
            ),
            _InformationField(
              l10n.userJobTitle,
              user.jobTitle,
            ),
            _InformationField(
              l10n.userDepartment,
              user.department,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAvatar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: user.image.isEmpty
          ? _placeholder(context)
          : Image.network(
              user.image,
              fit: BoxFit.cover,
              cacheWidth: 240,
              errorBuilder: (
                context,
                error,
                stackTrace,
              ) {
                return _placeholder(context);
              },
            ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Center(
      child: Icon(
        Icons.person_outline_rounded,
        size: 48,
        color: Theme.of(context)
            .colorScheme
            .onPrimaryContainer,
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required List<_InformationField> fields,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final visibleFields = fields
        .where((field) => field.value.trim().isNotEmpty)
        .toList();

    if (visibleFields.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium
                    ?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
              ),

              const SizedBox(height: 16),

              for (final field in visibleFields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        field.label,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 4),

                      SelectableText(
                        field.value,
                        textDirection: field.direction,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InformationField {
  final String label;
  final String value;
  final TextDirection? direction;

  const _InformationField(
    this.label,
    this.value, {
    this.direction,
  });
}