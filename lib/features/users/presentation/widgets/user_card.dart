import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../../l10n/app_localizations.dart';
import '../../data/models/user_model.dart';

String userGenderLabel(
  AppLocalizations l10n,
  String gender,
) {
  return switch (gender.toLowerCase()) {
    'male' => l10n.userGenderMale,
    'female' => l10n.userGenderFemale,
    _ => l10n.userGenderUnspecified,
  };
}

String userRoleLabel(
  AppLocalizations l10n,
  String role,
) {
  return switch (role.toLowerCase()) {
    'admin' => l10n.userRoleAdmin,
    'moderator' => l10n.userRoleModerator,
    'user' => l10n.userRoleUser,
    _ => role,
  };
}

class UserCard extends StatelessWidget {
  final UserModel user;
  final VoidCallback onTap;

  const UserCard({
    super.key,
    required this.user,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toString();

    final age = user.age == null
        ? null
        : NumberFormat.decimalPattern(locale)
            .format(user.age);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatar(context),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    _buildContactItem(
                      context,
                      icon: Icons.email_outlined,
                      value: user.email,
                      textDirection: TextDirection.ltr,
                    ),

                    if (user.phone.isNotEmpty) ...[
                      const SizedBox(height: 6),

                      _buildContactItem(
                        context,
                        icon: Icons.phone_outlined,
                        value: user.phone,
                        textDirection: TextDirection.ltr,
                      ),
                    ],

                    if (user.address.city.isNotEmpty) ...[
                      const SizedBox(height: 6),

                      _buildContactItem(
                        context,
                        icon: Icons.location_on_outlined,
                        value: user.address.city,
                      ),
                    ],

                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment:
                          WrapCrossAlignment.center,
                      children: [
                        _buildRoleBadge(context),

                        if (user.gender.isNotEmpty)
                          Text(
                            userGenderLabel(
                              l10n,
                              user.gender,
                            ),
                            style: theme.textTheme.bodySmall,
                          ),

                        if (age != null)
                          Text(
                            '${l10n.userAge}: $age',
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              Icon(
                Icons.chevron_right_rounded,
                textDirection: Directionality.of(context),
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: user.image.isEmpty
          ? _avatarPlaceholder(context)
          : Image.network(
              user.image,
              fit: BoxFit.cover,
              cacheWidth: 160,
              errorBuilder: (
                context,
                error,
                stackTrace,
              ) {
                return _avatarPlaceholder(context);
              },
            ),
    );
  }

  Widget _avatarPlaceholder(BuildContext context) {
    return Center(
      child: Icon(
        Icons.person_outline_rounded,
        size: 34,
        color: Theme.of(context)
            .colorScheme
            .onPrimaryContainer,
      ),
    );
  }

  Widget _buildContactItem(
    BuildContext context, {
    required IconData icon,
    required String value,
    TextDirection? textDirection,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: colors.onSurfaceVariant,
        ),

        const SizedBox(width: 6),

        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: textDirection,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleBadge(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final isAdmin = user.role == 'admin';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: isAdmin
            ? colors.primaryContainer
            : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        userRoleLabel(l10n, user.role),
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: isAdmin
              ? colors.onPrimaryContainer
              : colors.onSecondaryContainer,
        ),
      ),
    );
  }
}