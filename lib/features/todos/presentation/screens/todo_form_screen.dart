import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';

import '../../data/models/todo_model.dart';
import '../../data/repositories/todos_repository.dart';

import '../cubit/todos_cubit.dart';
import '../cubit/todos_state.dart';

import 'todos_screen.dart'
    show showTodoUserPicker, todoFailureMessage;

// Todo form state.

class _TodoFormState {
  final String title;
  final String? userKey;
  final String? userName;
  final bool completed;
  final bool isLoadingUser;

  const _TodoFormState({
    this.title = '',
    this.userKey,
    this.userName,
    this.completed = false,
    this.isLoadingUser = false,
  });

  _TodoFormState copyWith({
    String? title,
    String? userKey,
    String? userName,
    bool? completed,
    bool? isLoadingUser,
  }) {
    return _TodoFormState(
      title: title ?? this.title,

      userKey: userKey ?? this.userKey,

      userName: userName ?? this.userName,

      completed: completed ?? this.completed,

      isLoadingUser:
          isLoadingUser ?? this.isLoadingUser,
    );
  }
}

// Todo form Cubit.

class _TodoFormCubit extends Cubit<_TodoFormState> {
  final TodosRepository _repository;

  CancelToken? _cancelToken;

  _TodoFormCubit(
    this._repository,
    TodoModel? todo,
  ) : super(
          _TodoFormState(
            title: todo?.title ?? '',
            userKey: todo?.userKey,
            completed: todo?.completed ?? false,
          ),
        );

  // Load assigned user details.

  Future<void> loadAssignedUser() async {
    final userKey = state.userKey;

    if (userKey == null || isClosed) {
      return;
    }

    _cancelToken?.cancel();

    final token = CancelToken();
    _cancelToken = token;

    emit(
      state.copyWith(
        isLoadingUser: true,
      ),
    );

    try {
      final user = await _repository.getUserByKey(
        userKey,
        cancelToken: token,
      );

      if (!_isActive(token)) return;

      emit(
        state.copyWith(
          userName: user.fullName,

          isLoadingUser: false,
        ),
      );
    } catch (_) {
      if (!_isActive(token)) return;

      emit(
        state.copyWith(
          isLoadingUser: false,
        ),
      );
    } finally {
      if (identical(_cancelToken, token)) {
        _cancelToken = null;
      }
    }
  }

  bool _isActive(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_cancelToken, token);
  }

  // Update todo title.

  void setTitle(String title) {
    if (isClosed) return;

    emit(
      state.copyWith(title: title),
    );
  }

  // Select assigned user.

  void selectUser(UserModel user) {
    if (isClosed) return;

    _cancelToken?.cancel();
    _cancelToken = null;

    emit(
      state.copyWith(
        userKey: user.recordKey,

        userName: user.fullName,

        isLoadingUser: false,
      ),
    );
  }

  // Update completion status.

  void setCompleted(bool completed) {
    if (isClosed) return;

    emit(
      state.copyWith(
        completed: completed,
      ),
    );
  }

  @override
  Future<void> close() {
    _cancelToken?.cancel();

    return super.close();
  }
}

// Todo form screen.

class TodoFormScreen extends StatelessWidget {
  final TodosRepository repository;
  final UsersRepository usersRepository;
  final TodoModel? todo;

  const TodoFormScreen({
    super.key,
    required this.repository,
    required this.usersRepository,
    this.todo,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<TodosCubit>(
          create: (_) => TodosCubit(repository),
        ),

        BlocProvider<_TodoFormCubit>(
          create: (_) => _TodoFormCubit(
            repository,
            todo,
          )..loadAssignedUser(),
        ),
      ],

      child: _TodoFormView(
        usersRepository: usersRepository,
        todo: todo,
      ),
    );
  }
}

class _TodoFormView extends StatefulWidget {
  final UsersRepository usersRepository;
  final TodoModel? todo;

  const _TodoFormView({
    required this.usersRepository,
    this.todo,
  });

  @override
  State<_TodoFormView> createState() =>
      _TodoFormViewState();
}

class _TodoFormViewState extends State<_TodoFormView> {
  final _formKey = GlobalKey<FormState>();

  bool _discardDialogOpen = false;

  bool get _isEditing => widget.todo != null;

  // Check unsaved changes.

  bool _hasChanges(_TodoFormState state) {
    final original = widget.todo;

    if (original == null) {
      return state.title.trim().isNotEmpty ||
          state.userKey != null ||
          state.completed;
    }

    return state.title.trim() != original.title ||
        state.userKey != original.userKey ||
        state.completed != original.completed;
  }

  // Select assigned user.

  Future<void> _selectUser(
    BuildContext context,
  ) async {
    final formCubit =
        context.read<_TodoFormCubit>();

    final user = await showTodoUserPicker(
      context: context,

      repository: widget.usersRepository,
    );

    if (!context.mounted ||
        formCubit.isClosed ||
        user == null) {
      return;
    }

    formCubit.selectUser(user);
  }

  // Get assigned user label.

  String _getUserLabel(
    AppLocalizations l10n,
    _TodoFormState state,
  ) {
    final name = state.userName?.trim();

    if (name != null && name.isNotEmpty) {
      return name;
    }

    final key = state.userKey;

    if (key == null) {
      return l10n.todoSelectUser;
    }

    if (key.startsWith('remote:')) {
      return '#${key.substring(7)}';
    }

    return l10n.todoUnknownUser;
  }

  // Save todo.

  Future<void> _save(
    BuildContext context,
  ) async {
    final l10n = AppLocalizations.of(context);

    final cubit = context.read<TodosCubit>();

    final formState =
        context.read<_TodoFormCubit>().state;

    if (cubit.state.isBusy) {
      return;
    }

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final userKey = formState.userKey;

    if (userKey == null) {
      _showMessage(
        context,
        l10n.todoUserRequired,
        isError: true,
      );

      return;
    }

    FocusScope.of(context).unfocus();

    TodoModel? result;

    final original = widget.todo;

    if (original == null) {
      result = await cubit.createTodo(
        title: formState.title,
        userKey: userKey,
        completed: formState.completed,
      );
    } else {
      result = await cubit.updateTodo(
        original: original,
        title: formState.title,
        userKey: userKey,
        completed: formState.completed,
      );
    }

    if (!context.mounted || cubit.isClosed) {
      return;
    }

    if (result == null) {
      _showMessage(
        context,

        todoFailureMessage(
          l10n,
          cubit.state.actionError,
        ),

        isError: true,
      );

      cubit.clearAction();

      return;
    }

    _showMessage(
      context,
      l10n.todoSaved,
    );

    Navigator.pop<dynamic>(
      context,
      true,
    );
  }

  // Show feedback message.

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

  // Confirm discarding unsaved changes.

  Future<void> _confirmDiscard(
    BuildContext context,
  ) async {
    if (_discardDialogOpen ||
        context.read<TodosCubit>().state.isBusy) {
      return;
    }

    _discardDialogOpen = true;

    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            l10n.todoDiscardTitle,
          ),

          content: Text(
            l10n.todoDiscardMessage,
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child: Text(l10n.back),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              child: Text(l10n.todoDiscard),
            ),
          ],
        );
      },
    );

    _discardDialogOpen = false;

    if (!context.mounted || confirmed != true) {
      return;
    }

    Navigator.pop<dynamic>(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<TodosCubit, TodosState>(
      builder: (context, actionState) {
        return BlocBuilder<
            _TodoFormCubit,
            _TodoFormState>(
          builder: (context, formState) {
            final formCubit =
                context.read<_TodoFormCubit>();

            final isBusy = actionState.isBusy;

            final hasChanges =
                _hasChanges(formState);

            return PopScope<dynamic>(
              canPop: !isBusy && !hasChanges,

              onPopInvokedWithResult: (
                didPop,
                result,
              ) {
                if (!didPop &&
                    !isBusy &&
                    hasChanges) {
                  _confirmDiscard(context);
                }
              },

              child: Scaffold(
                appBar: AppBar(
                  title: Text(
                    _isEditing
                        ? l10n.todoEdit
                        : l10n.todoAdd,
                  ),
                ),

                body: Form(
                  key: _formKey,

                  child: ListView(
                    padding:
                        const EdgeInsets.all(16),

                    children: [
                      // Todo title.

                      TextFormField(
                        initialValue:
                            widget.todo?.title ?? '',

                        enabled: !isBusy,

                        minLines: 3,

                        maxLines: 6,

                        textCapitalization:
                            TextCapitalization.sentences,

                        onChanged: formCubit.setTitle,

                        decoration: InputDecoration(
                          labelText: l10n.todoTitle,

                          hintText: l10n.todoTitleHint,

                          alignLabelWithHint: true,

                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(
                              12,
                            ),
                          ),
                        ),

                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return l10n.todoTitleRequired;
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Assigned user.

                      Card(
                        child: ListTile(
                          enabled: !isBusy,

                          leading: const CircleAvatar(
                            child: Icon(
                              Icons.person_outline,
                            ),
                          ),

                          title: Text(
                            l10n.todoAssignedUser,
                          ),

                          subtitle: Text(
                            _getUserLabel(
                              l10n,
                              formState,
                            ),
                          ),

                          trailing:
                              formState.isLoadingUser
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,

                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons
                                          .keyboard_arrow_down,
                                    ),

                          onTap: isBusy
                              ? null
                              : () =>
                                  _selectUser(context),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Todo completion status.

                      Card(
                        child: SwitchListTile(
                          title: Text(
                            l10n.todoStatus,
                          ),

                          subtitle: Text(
                            formState.completed
                                ? l10n.todoCompleted
                                : l10n.todoPending,
                          ),

                          secondary: const Icon(
                            Icons.task_alt_outlined,
                          ),

                          value: formState.completed,

                          onChanged: isBusy
                              ? null
                              : formCubit.setCompleted,
                        ),
                      ),

                      const SizedBox(height: 16),

                      if (isBusy)
                        const LinearProgressIndicator(),
                    ],
                  ),
                ),

                // Save button.

                bottomNavigationBar: SafeArea(
                  top: false,

                  child: Padding(
                    padding:
                        const EdgeInsets.all(16),

                    child: FilledButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _save(context),

                      icon: isBusy
                          ? const SizedBox(
                              width: 20,
                              height: 20,

                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.save_outlined,
                            ),

                      label: Text(
                        isBusy
                            ? l10n.todoSaving
                            : l10n.save,
                      ),

                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          double.infinity,
                          54,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}