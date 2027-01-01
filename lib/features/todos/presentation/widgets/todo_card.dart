import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

import '../../data/models/todo_model.dart';

enum _TodoMenuAction {
  edit,
  delete,
}

class TodoCard extends StatelessWidget {
  final TodoModel todo;

  final String? userName;

  final ValueChanged<bool> onCompletionChanged;

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  final bool isBusy;
  final bool enabled;

  const TodoCard({
    super.key,
    required this.todo,
    this.userName,
    required this.onCompletionChanged,
    required this.onEdit,
    required this.onDelete,
    this.isBusy = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final canInteract = enabled && !isBusy;

    final name = userName?.trim();

    final assignedUser =
        name != null && name.isNotEmpty
            ? name
            : todo.userId != null
                ? '#${todo.userId}'
                : l10n.todoUnknownUser;

    return Card(
      margin: const EdgeInsets.only(
        bottom: 12,
      ),

      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            // Completion checkbox.

            if (isBusy)
              const SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  ),
                ),
              )
            else
              Tooltip(
                message: todo.completed
                    ? l10n.todoMarkPending
                    : l10n.todoMarkCompleted,

                child: Checkbox(
                  value: todo.completed,

                  onChanged: canInteract
                      ? (value) {
                          if (value != null) {
                            onCompletionChanged(value);
                          }
                        }
                      : null,
                ),
              ),

            const SizedBox(width: 8),

            // Todo information.

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                ),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    // Todo title.

                    Text(
                      todo.title,

                      style: theme.textTheme.titleMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w600,

                            decoration: todo.completed
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,

                            color: todo.completed
                                ? colors.onSurfaceVariant
                                : colors.onSurface,
                          ),
                    ),

                    const SizedBox(height: 8),

                    // Assigned user.

                    Row(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),

                        const SizedBox(width: 6),

                        Expanded(
                          child: Text(
                            '${l10n.todoAssignedUser}: '
                            '$assignedUser',

                            style:
                                theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Todo status badges.

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,

                      children: [
                        if (todo.completed)
                          _TodoBadge(
                            label: l10n.todoCompleted,

                            icon: Icons.check_circle_outline,

                            backgroundColor:
                                colors.primaryContainer,

                            foregroundColor:
                                colors.onPrimaryContainer,
                          )
                        else
                          _TodoBadge(
                            label: l10n.todoPending,

                            icon: Icons.schedule,

                            backgroundColor:
                                colors.secondaryContainer,

                            foregroundColor:
                                colors.onSecondaryContainer,
                          ),

                        if (todo.isLocalOnly)
                          _TodoBadge(
                            label: l10n.todoLocalOnly,

                            icon: Icons.storage_outlined,

                            backgroundColor:
                                colors.tertiaryContainer,

                            foregroundColor:
                                colors.onTertiaryContainer,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Edit and delete menu.

            PopupMenuButton<_TodoMenuAction>(
              enabled: canInteract,

              tooltip: l10n.todoActions,

              onSelected: (action) {
                switch (action) {
                  case _TodoMenuAction.edit:
                    onEdit();
                    break;

                  case _TodoMenuAction.delete:
                    onDelete();
                    break;
                }
              },

              itemBuilder: (context) => [
                PopupMenuItem<_TodoMenuAction>(
                  value: _TodoMenuAction.edit,

                  child: Row(
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                      ),

                      const SizedBox(width: 12),

                      Text(l10n.edit),
                    ],
                  ),
                ),

                PopupMenuItem<_TodoMenuAction>(
                  value: _TodoMenuAction.delete,

                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        color: colors.error,
                      ),

                      const SizedBox(width: 12),

                      Text(
                        l10n.delete,

                        style: TextStyle(
                          color: colors.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Todo status badge.

class _TodoBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;

  const _TodoBadge({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),

      decoration: BoxDecoration(
        color: backgroundColor,

        borderRadius: BorderRadius.circular(20),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,
            size: 15,
            color: foregroundColor,
          ),

          const SizedBox(width: 5),

          Flexible(
            child: Text(
              label,

              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}