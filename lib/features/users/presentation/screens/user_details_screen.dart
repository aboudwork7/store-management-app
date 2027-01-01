import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../data/dao/user_override_dao.dart';
import '../../data/datasources/users_remote_datasource.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/users_repository.dart';
import '../cubit/users_cubit.dart';
import '../cubit/users_state.dart';
import '../widgets/user_information.dart';

class UserDetailsScreen extends StatelessWidget {
  final String recordKey;

  const UserDetailsScreen({
    super.key,
    required this.recordKey,
  });

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthCubit>().state;
    final l10n = AppLocalizations.of(context);

    if (authState is! AuthAuthenticated) {
      return Scaffold(
        body: Center(
          child: Text(l10n.sessionExpired),
        ),
      );
    }

    return BlocProvider(
      create: (context) {
        final repository = UsersRepository(
          UsersRemoteDataSource(
            context.read<ApiClient>().dio,
          ),
          UserOverrideDao(
            context.read<AppDatabase>(),
          ),
          accountId: authState.user.id,
        );

        final cubit = UserDetailsCubit(repository);

        unawaited(cubit.loadUser(recordKey));

        return cubit;
      },
      child: const _UserDetailsView(),
    );
  }
}

class _UserDetailsView extends StatelessWidget {
  const _UserDetailsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<UserDetailsCubit, UserDetailsState>(
      builder: (context, state) {
        return PopScope<dynamic>(
          canPop: !state.isBusy,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.userDetails),
            ),
            body: _buildBody(context, state),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    UserDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    if (state.status == UserDetailsStatus.initial ||
        state.status == UserDetailsStatus.loading ||
        state.status == UserDetailsStatus.deleted) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state.status == UserDetailsStatus.failure) {
      return _buildError(context, state.errorType);
    }

    final user = state.user;

    if (user == null) {
      return Center(
        child: Text(l10n.noData),
      );
    }

    return _buildUserContent(context, state, user);
  }

  Widget _buildUserContent(
    BuildContext context,
    UserDetailsState state,
    UserModel user,
  ) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          UserInformation(user: user),

          if (state.actionErrorType != null) ...[
            Text(
              _errorMessage(
                l10n,
                state.actionErrorType,
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.error),
            ),

            const SizedBox(height: 16),
          ],

          FilledButton.icon(
            onPressed: state.isBusy
                ? null
                : () => _editUser(context, user),
            icon: const Icon(Icons.edit_outlined),
            label: Text(l10n.edit),
          ),

          const SizedBox(height: 12),

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
            ),
            onPressed: state.isBusy
                ? null
                : () => _confirmDelete(context, user),
            icon: state.isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.delete_outline),
            label: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  // Open edit user form.
  Future<void> _editUser(
    BuildContext context,
    UserModel user,
  ) async {
    final changed = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.userForm,
      arguments: user,
    );

    if (!context.mounted) return;

    if (changed == true) {
      Navigator.pop(context, true);
    }
  }

  // Confirm deleting user.
  Future<void> _confirmDelete(
    BuildContext context,
    UserModel user,
  ) async {
    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors =
            Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          title: Text(l10n.delete),
          content: Text(
            '${l10n.confirmDeleteUser}\n\n'
            '${user.fullName}',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text(l10n.cancel),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );

    if (!context.mounted || confirmed != true) return;

    final deleted = await context
        .read<UserDetailsCubit>()
        .deleteUser();

    if (!context.mounted) return;

    if (deleted) {
      Navigator.pop(context, true);
    }
  }

  Widget _buildError(
    BuildContext context,
    ApiErrorType? type,
  ) {
    final l10n = AppLocalizations.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage(l10n, type),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            FilledButton.icon(
              onPressed:
                  context.read<UserDetailsCubit>().retry,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  String _errorMessage(
    AppLocalizations l10n,
    ApiErrorType? type,
  ) {
    return switch (type) {
      ApiErrorType.connection => l10n.connectionError,
      ApiErrorType.timeout => l10n.timeoutError,
      ApiErrorType.unauthorized => l10n.unauthorizedError,
      ApiErrorType.forbidden => l10n.forbiddenError,
      ApiErrorType.notFound => l10n.notFoundError,
      ApiErrorType.validation => l10n.validationError,
      ApiErrorType.rateLimited => l10n.rateLimitedError,
      ApiErrorType.server => l10n.serverError,
      ApiErrorType.badCertificate => l10n.badCertificateError,
      ApiErrorType.cancelled => l10n.cancelledError,
      _ => l10n.unknownError,
    };
  }
}