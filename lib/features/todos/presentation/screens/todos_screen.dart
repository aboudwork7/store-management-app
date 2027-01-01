import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';

import 'package:store/features/carts/presentation/widgets/customer_selector.dart'
    show showCartPicker;

import '../../data/models/todo_model.dart';
import '../../data/repositories/todos_repository.dart';

import '../cubit/todos_cubit.dart';
import '../cubit/todos_state.dart';

import '../widgets/todo_card.dart';
import '../widgets/todo_filter.dart';

// Shared todo error messages.

String todoFailureMessage(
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

// Shared user picker for todos.

Future<UserModel?> showTodoUserPicker({
  required BuildContext context,
  required UsersRepository repository,
}) {
  final l10n = AppLocalizations.of(context);

  return showCartPicker<UserModel>(
    context: context,

    title: l10n.todoSelectUser,

    emptyMessage: l10n.noUsersFound,

    loadMoreLabel: l10n.loadMoreUsers,

    keyOf: (user) => user.recordKey,

    loader: (query, skip, token) async {
      final page = await repository.fetchUsers(
        query: query,
        skip: skip,
        limit: 20,
        cancelToken: token,
      );

      return (
        items: page.users,
        nextSkip: page.nextSkip,
        hasMore: page.hasMore,
      );
    },

    itemBuilder: (context, user, select) {
      return ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.person_outline),
        ),

        title: Text(user.fullName),

        subtitle: Text(
          user.email.isEmpty
              ? user.username
              : user.email,
        ),

        onTap: select,
      );
    },
  );
}

// User names Cubit.

class _TodoUsersCubit extends Cubit<Map<String, String>> {
  final UsersRepository _repository;

  CancelToken? _cancelToken;

  _TodoUsersCubit(this._repository)
      : super(const {});

  bool _isActive(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_cancelToken, token);
  }

  Future<void> load() async {
    if (isClosed) return;

    _cancelToken?.cancel();

    final token = CancelToken();
    _cancelToken = token;

    final names = <String, String>{};

    int skip = 0;

    try {
      while (true) {
        final page = await _repository.fetchUsers(
          limit: 50,
          skip: skip,
          cancelToken: token,
        );

        if (!_isActive(token)) return;

        for (final user in page.users) {
          if (user.fullName.trim().isNotEmpty) {
            names[user.recordKey] = user.fullName;
          }
        }

        if (!page.hasMore ||
            page.nextSkip <= skip) {
          break;
        }

        skip = page.nextSkip;
      }

      if (!_isActive(token)) return;

      emit(
        Map<String, String>.unmodifiable(names),
      );
    } catch (_) {
      // Keep available names if user loading fails.

      if (_isActive(token) && names.isNotEmpty) {
        emit(
          Map<String, String>.unmodifiable({
            ...state,
            ...names,
          }),
        );
      }
    } finally {
      if (identical(_cancelToken, token)) {
        _cancelToken = null;
      }
    }
  }

  void remember(UserModel user) {
    if (isClosed) return;

    emit(
      Map<String, String>.unmodifiable({
        ...state,
        user.recordKey: user.fullName,
      }),
    );
  }

  @override
  Future<void> close() {
    _cancelToken?.cancel();

    return super.close();
  }
}

// Todos screen.

class TodosScreen extends StatelessWidget {
  final TodosRepository repository;
  final UsersRepository usersRepository;

  const TodosScreen({
    super.key,
    required this.repository,
    required this.usersRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<TodosCubit>(
          create: (_) => TodosCubit(repository)
            ..initialize(),
        ),

        BlocProvider<_TodoUsersCubit>(
          create: (_) => _TodoUsersCubit(
            usersRepository,
          )..load(),
        ),
      ],

      child: _TodosView(
        usersRepository: usersRepository,
      ),
    );
  }
}

class _TodosView extends StatefulWidget {
  final UsersRepository usersRepository;

  const _TodosView({
    required this.usersRepository,
  });

  @override
  State<_TodosView> createState() => _TodosViewState();
}

class _TodosViewState extends State<_TodosView> {
  final TextEditingController _searchController =
      TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }

  // Refresh tasks and user names.

  Future<void> _refresh(
    BuildContext context,
  ) async {
    final cubit = context.read<TodosCubit>();
    final usersCubit = context.read<_TodoUsersCubit>();

    if (cubit.state.isBusy ||
        cubit.state.isLoading ||
        cubit.state.isRefreshing) {
      return;
    }

    await Future.wait([
      cubit.refreshTodos(),
      usersCubit.load(),
    ]);
  }

  // Select user for filtering.

  Future<void> _selectUser(
    BuildContext context,
  ) async {
    final cubit = context.read<TodosCubit>();
    final usersCubit = context.read<_TodoUsersCubit>();

    final user = await showTodoUserPicker(
      context: context,
      repository: widget.usersRepository,
    );

    if (!context.mounted ||
        cubit.isClosed ||
        usersCubit.isClosed ||
        user == null) {
      return;
    }

    usersCubit.remember(user);

    cubit.setUserFilter(user.recordKey);
  }

  // Open create or edit screen.

  Future<void> _openForm(
    BuildContext context, {
    TodoModel? todo,
  }) async {
    final result = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.todoForm,
      arguments: todo,
    );

    if (!context.mounted) return;

    if (result == true) {
      await _refresh(context);
    }
  }

  // Confirm todo deletion.

  Future<void> _confirmDelete(
    BuildContext context,
    TodoModel todo,
  ) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<TodosCubit>();

    if (cubit.state.isBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        final colors = Theme.of(
          dialogContext,
        ).colorScheme;

        return AlertDialog(
          title: Text(l10n.delete),

          content: Text(
            l10n.todoConfirmDelete,
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child: Text(l10n.cancel),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),

              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );

    if (!context.mounted ||
        cubit.isClosed ||
        confirmed != true) {
      return;
    }

    await cubit.deleteTodo(todo);
  }

  // Show operation messages.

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

    return BlocConsumer<TodosCubit, TodosState>(
      listenWhen: (previous, current) {
        return previous.actionStatus !=
            current.actionStatus;
      },

      listener: (context, state) {
        if (state.actionStatus ==
            TodoActionStatus.success) {
          final message = switch (state.action) {
            TodoAction.delete => l10n.todoDeleted,

            TodoAction.changeCompletion =>
              state.actionTodo?.completed == true
                  ? l10n.todoMarkedCompleted
                  : l10n.todoMarkedPending,

            _ => l10n.todoSaved,
          };

          _showMessage(context, message);

          context.read<TodosCubit>().clearAction();
        }

        if (state.actionStatus ==
            TodoActionStatus.failure) {
          _showMessage(
            context,

            todoFailureMessage(
              l10n,
              state.actionError,
            ),

            isError: true,
          );

          context.read<TodosCubit>().clearAction();
        }
      },

      builder: (context, state) {
        final canInteract =
            !state.isBusy &&
            !state.isLoading &&
            !state.isRefreshing;

        return PopScope<dynamic>(
          canPop: !state.isBusy,

          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.tasks),

              actions: [
                IconButton(
                  tooltip: l10n.refresh,

                  onPressed: canInteract
                      ? () => _refresh(context)
                      : null,

                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),

            body: Column(
              children: [
                if (state.isRefreshing || state.isBusy)
                  const LinearProgressIndicator(),

                Expanded(
                  child: BlocBuilder<
                      _TodoUsersCubit,
                      Map<String, String>>(
                    builder: (context, names) {
                      return _buildBody(
                        context,
                        state,
                        names,
                        canInteract,
                      );
                    },
                  ),
                ),
              ],
            ),

            floatingActionButton:
                FloatingActionButton.extended(
              onPressed: canInteract
                  ? () => _openForm(context)
                  : null,

              icon: const Icon(Icons.add),

              label: Text(l10n.todoAdd),
            ),
          ),
        );
      },
    );
  }

  // Build screen body.

  Widget _buildBody(
    BuildContext context,
    TodosState state,
    Map<String, String> names,
    bool canInteract,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<TodosCubit>();

    if (state.isInitial || state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final todos = state.filteredTodos;

    return RefreshIndicator(
      onRefresh: () => _refresh(context),

      child: CustomScrollView(
        physics:
            const AlwaysScrollableScrollPhysics(),

        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                16,
                16,
                8,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                children: [
                  if (state.isFailure) ...[
                    _MessageCard(
                      message: todoFailureMessage(
                        l10n,
                        state.errorType,
                      ),

                      isError: true,

                      onRetry: canInteract
                          ? () => _refresh(context)
                          : null,
                    ),

                    const SizedBox(height: 12),
                  ],

                  if (state.isPartial) ...[
                    _MessageCard(
                      message: l10n.todoPartialData,

                      onRetry: canInteract
                          ? () => _refresh(context)
                          : null,
                    ),

                    const SizedBox(height: 12),
                  ],

                  // Todo statistics.

                  if (!state.isFailure ||
                      state.todos.isNotEmpty) ...[
                    _TodoStatistics(state: state),

                    const SizedBox(height: 12),
                  ],

                  // Search and filters.

                  TodoFilter(
                    state: state,

                    searchController: _searchController,

                    selectedUserName:
                        names[state.userKeyFilter],

                    onQueryChanged: cubit.setQuery,

                    onStatusChanged:
                        cubit.setStatusFilter,

                    onSelectUser: () =>
                        _selectUser(context),

                    onClearUser: () {
                      cubit.setUserFilter(null);
                    },

                    onClearFilters: cubit.clearFilters,

                    enabled: canInteract,
                  ),
                ],
              ),
            ),
          ),

          // Empty state.

          if (todos.isEmpty && !state.isFailure)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),

                child: Column(
                  children: [
                    Icon(
                      Icons.task_alt_outlined,
                      size: 64,

                      color: Theme.of(context)
                          .colorScheme
                          .outline,
                    ),

                    const SizedBox(height: 16),

                    Text(
                      state.isPartial &&
                              state.todos.isEmpty
                          ? l10n.todoNoLocalTasks
                          : state.hasFilters
                              ? l10n.todoNoMatches
                              : l10n.noTasks,

                      textAlign: TextAlign.center,
                    ),

                    if (state.hasFilters) ...[
                      const SizedBox(height: 8),

                      TextButton(
                        onPressed: canInteract
                            ? () {
                                _searchController.clear();

                                cubit.clearFilters();
                              }
                            : null,

                        child: Text(
                          l10n.todoClearFilters,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // Todos list.

          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
            ),

            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final todo = todos[index];

                  return TodoCard(
                    key: ValueKey(todo.recordKey),

                    todo: todo,

                    userName: names[todo.userKey],

                    isBusy: state.isTodoBusy(
                      todo.recordKey,
                    ),

                    enabled: canInteract,

                    onCompletionChanged: (value) {
                      cubit.setCompleted(
                        todo,
                        value,
                      );
                    },

                    onEdit: () {
                      _openForm(
                        context,
                        todo: todo,
                      );
                    },

                    onDelete: () {
                      _confirmDelete(
                        context,
                        todo,
                      );
                    },
                  );
                },

                childCount: todos.length,
              ),
            ),
          ),

          // Space for floating action button.

          const SliverToBoxAdapter(
            child: SizedBox(height: 100),
          ),
        ],
      ),
    );
  }
}

// Statistics card.

class _TodoStatistics extends StatelessWidget {
  final TodosState state;

  const _TodoStatistics({
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final formatter = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    final percentage = NumberFormat.percentPattern(
      l10n.localeName,
    ).format(state.completionRate);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            Text(
              state.isPartial
                  ? l10n.todoAvailableStats
                  : l10n.tasksSummary,

              style: theme.textTheme.titleMedium,
            ),

            const SizedBox(height: 20),

            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Expanded(
                  child: _StatisticItem(
                    label: l10n.totalTasks,

                    value: formatter.format(
                      state.totalTodos,
                    ),

                    color: colors.primary,
                  ),
                ),

                Expanded(
                  child: _StatisticItem(
                    label: l10n.completedTasks,

                    value: formatter.format(
                      state.completedTodos,
                    ),

                    color: colors.tertiary,
                  ),
                ),

                Expanded(
                  child: _StatisticItem(
                    label: l10n.pendingTasks,

                    value: formatter.format(
                      state.pendingTodos,
                    ),

                    color: colors.secondary,
                  ),
                ),
              ],
            ),

            const Divider(height: 32),

            Row(
              children: [
                Expanded(
                  child: Text(l10n.completionRate),
                ),

                Text(
                  percentage,

                  style: theme.textTheme.titleMedium
                      ?.copyWith(
                        fontWeight: FontWeight.bold,

                        color: colors.primary,
                      ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            ClipRRect(
              borderRadius:
                  BorderRadius.circular(10),

              child: LinearProgressIndicator(
                value: state.completionRate,

                minHeight: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatisticItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatisticItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 4,
      ),

      child: Column(
        children: [
          Text(
            value,

            textAlign: TextAlign.center,

            style: theme.textTheme.headlineMedium
                ?.copyWith(
                  color: color,

                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 6),

          Text(
            label,

            textAlign: TextAlign.center,

            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

// Error and partial-data messages.

class _MessageCard extends StatelessWidget {
  final String message;
  final bool isError;
  final VoidCallback? onRetry;

  const _MessageCard({
    required this.message,
    this.isError = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final foregroundColor = isError
        ? colors.onErrorContainer
        : colors.onSecondaryContainer;

    return Card(
      color: isError
          ? colors.errorContainer
          : colors.secondaryContainer,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Icon(
                  isError
                      ? Icons.error_outline
                      : Icons.cloud_off_outlined,

                  color: foregroundColor,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    message,

                    style: TextStyle(
                      color: foregroundColor,
                    ),
                  ),
                ),
              ],
            ),

            if (onRetry != null)
              TextButton.icon(
                onPressed: onRetry,

                icon: const Icon(Icons.refresh),

                label: Text(l10n.retry),
              ),
          ],
        ),
      ),
    );
  }
}