import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../data/dao/user_override_dao.dart';
import '../../data/datasources/users_remote_datasource.dart';
import '../../data/repositories/users_repository.dart';
import '../cubit/users_cubit.dart';
import '../cubit/users_state.dart';
import '../widgets/user_card.dart';
import '../widgets/user_filter.dart';

class UsersScreen extends StatelessWidget {
  const UsersScreen({super.key});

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

        final cubit = UsersCubit(repository);

        unawaited(cubit.initialize());

        return cubit;
      },
      child: const _UsersView(),
    );
  }
}

class _UsersView extends StatefulWidget {
  const _UsersView();

  @override
  State<_UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<_UsersView> {
  final TextEditingController _searchController =
      TextEditingController();

  final ScrollController _scrollController =
      ScrollController();

  @override
  void initState() {
    super.initState();

    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final cubit = context.read<UsersCubit>();

    if (_scrollController.position.extentAfter < 400 &&
        cubit.state.loadMoreErrorType == null) {
      unawaited(cubit.loadMore());
    }
  }

  Future<void> _openUser(String recordKey) async {
    FocusScope.of(context).unfocus();

    final changed = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.userDetails,
      arguments: recordKey,
    );

    if (!mounted) return;

    if (changed == true) {
      await context.read<UsersCubit>().refresh();
    }
  }

  Future<void> _openAddUser() async {
    FocusScope.of(context).unfocus();

    final changed = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.userForm,
    );

    if (!mounted) return;

    if (changed == true) {
      await context.read<UsersCubit>().refresh();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<UsersCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.users),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            onPressed: cubit.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddUser,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(l10n.add),
      ),

      body: BlocBuilder<UsersCubit, UsersState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: cubit.refresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,

              slivers: [
                SliverToBoxAdapter(
                  child: _buildFilters(context, state),
                ),

                if (state.isRefreshing)
                  const SliverToBoxAdapter(
                    child: LinearProgressIndicator(),
                  ),

                if (state.status == UsersStatus.success &&
                    state.errorType != null)
                  SliverToBoxAdapter(
                    child: _buildError(
                      context,
                      state.errorType,
                      cubit.refresh,
                    ),
                  ),

                if (state.status == UsersStatus.initial ||
                    state.status == UsersStatus.loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (state.status == UsersStatus.failure)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildError(
                      context,
                      state.errorType,
                      cubit.loadUsers,
                    ),
                  )
                else if (state.users.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmpty(context),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: _buildResultsCount(context, state),
                  ),

                  _buildUsersList(context, state),

                  SliverToBoxAdapter(
                    child: _buildFooter(context, state),
                  ),
                ],

                const SliverToBoxAdapter(
                  child: SizedBox(height: 96),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilters(
    BuildContext context,
    UsersState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<UsersCubit>();

    final hasFilters =
        state.query.isNotEmpty ||
        state.gender.isNotEmpty ||
        state.role.isNotEmpty ||
        state.sort != UserSort.none;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            onChanged: cubit.onSearchChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              unawaited(cubit.loadUsers());
            },
            decoration: InputDecoration(
              hintText: l10n.search,
              prefixIcon: const Icon(Icons.search_rounded),
              border: const OutlineInputBorder(),
              suffixIcon: state.query.isNotEmpty
                  ? IconButton(
                      tooltip: l10n.clearSearch,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        cubit.onSearchChanged('');
                      },
                    )
                  : null,
            ),
          ),

          const SizedBox(height: 16),

          UserFilter(
            selectedGender: state.gender,
            selectedRole: state.role,
            selectedSort: state.sort,
            onGenderChanged: cubit.setGender,
            onRoleChanged: cubit.setRole,
            onSortChanged: cubit.setSort,
          ),

          if (hasFilters)
            Align(
              alignment:
                  AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  _searchController.clear();

                  unawaited(cubit.clearFilters());
                },
                icon: const Icon(Icons.clear_all),
                label: Text(l10n.clearUserFilters),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResultsCount(
    BuildContext context,
    UsersState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toString();

    final total = NumberFormat.decimalPattern(
      locale,
    ).format(state.total);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12,
      ),
      child: Text(
        '${l10n.userResults}: $total',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }

  Widget _buildUsersList(
    BuildContext context,
    UsersState state,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final user = state.users[index];

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: UserCard(
                key: ValueKey(user.recordKey),
                user: user,
                onTap: () {
                  unawaited(
                    _openUser(user.recordKey),
                  );
                },
              ),
            );
          },
          childCount: state.users.length,
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    UsersState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<UsersCubit>();

    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (state.loadMoreErrorType != null) {
      return _buildError(
        context,
        state.loadMoreErrorType,
        cubit.loadMore,
      );
    }

    if (state.hasMore) {
      return Center(
        child: TextButton(
          onPressed:
              state.isRefreshing ? null : cubit.loadMore,
          child: Text(l10n.loadMoreUsers),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildEmpty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.people_outline_rounded,
            size: 72,
            color: colors.onSurfaceVariant,
          ),

          const SizedBox(height: 16),

          Text(
            l10n.noUsersFound,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildError(
    BuildContext context,
    ApiErrorType? type,
    VoidCallback onRetry,
  ) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage(l10n, type),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 8),

            OutlinedButton.icon(
              onPressed: onRetry,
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