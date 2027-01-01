import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../../l10n/app_localizations.dart';

import '../cubit/todos_state.dart';

class TodoFilter extends StatelessWidget {
  final TodosState state;

  final TextEditingController searchController;

  final String? selectedUserName;

  final ValueChanged<String> onQueryChanged;

  final ValueChanged<TodoStatusFilter>
      onStatusChanged;

  final VoidCallback onSelectUser;
  final VoidCallback onClearUser;
  final VoidCallback onClearFilters;

  final bool enabled;

  const TodoFilter({
    super.key,
    required this.state,
    required this.searchController,
    this.selectedUserName,
    required this.onQueryChanged,
    required this.onStatusChanged,
    required this.onSelectUser,
    required this.onClearUser,
    required this.onClearFilters,
    this.enabled = true,
  });

  // Get selected user label.

  String _getUserLabel(
    AppLocalizations l10n,
  ) {
    final userKey = state.userKeyFilter;

    if (userKey == null) {
      return l10n.todoAllUsers;
    }

    final name = selectedUserName?.trim();

    if (name != null && name.isNotEmpty) {
      return name;
    }

    if (userKey.startsWith('remote:')) {
      return '#${userKey.substring(7)}';
    }

    return l10n.todoUnknownUser;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final results = NumberFormat.decimalPattern(
      l10n.localeName,
    ).format(state.filteredCount);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            // Search field.

            TextField(
              controller: searchController,

              enabled: enabled,

              onChanged: onQueryChanged,

              textInputAction: TextInputAction.search,

              decoration: InputDecoration(
                hintText: l10n.todoSearchHint,

                prefixIcon: const Icon(
                  Icons.search,
                ),

                suffixIcon: state.query.isNotEmpty
                    ? IconButton(
                        tooltip: l10n.clearSearch,

                        onPressed: enabled
                            ? () {
                                searchController.clear();

                                onQueryChanged('');
                              }
                            : null,

                        icon: const Icon(
                          Icons.close,
                        ),
                      )
                    : null,

                border: OutlineInputBorder(
                  borderRadius:
                      BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Completion status filters.

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: [
                _buildStatusChip(
                  context: context,

                  label: l10n.todoAllTasks,

                  filter: TodoStatusFilter.all,

                  icon: Icons.list_alt_outlined,
                ),

                _buildStatusChip(
                  context: context,

                  label: l10n.completedTasks,

                  filter: TodoStatusFilter.completed,

                  icon: Icons.check_circle_outline,
                ),

                _buildStatusChip(
                  context: context,

                  label: l10n.pendingTasks,

                  filter: TodoStatusFilter.pending,

                  icon: Icons.schedule,
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Assigned user filter.

            Text(
              l10n.todoFilterUser,

              style: theme.textTheme.labelLarge,
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: enabled
                        ? onSelectUser
                        : null,

                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        double.infinity,
                        48,
                      ),
                    ),

                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline,
                          size: 20,
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            _getUserLabel(l10n),

                            maxLines: 1,

                            overflow:
                                TextOverflow.ellipsis,
                          ),
                        ),

                        const Icon(
                          Icons.keyboard_arrow_down,
                        ),
                      ],
                    ),
                  ),
                ),

                if (state.userKeyFilter != null) ...[
                  const SizedBox(width: 8),

                  IconButton(
                    tooltip: l10n.todoClearUserFilter,

                    onPressed: enabled
                        ? onClearUser
                        : null,

                    icon: const Icon(
                      Icons.close,
                    ),
                  ),
                ],
              ],
            ),

            const Divider(height: 24),

            // Search results and clear filters.

            Row(
              children: [
                Expanded(
                  child: Text(
                    '${l10n.todoResults}: $results',

                    style: theme.textTheme.bodyMedium
                        ?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),

                if (state.hasFilters)
                  TextButton.icon(
                    onPressed: enabled
                        ? () {
                            searchController.clear();

                            onClearFilters();
                          }
                        : null,

                    icon: const Icon(
                      Icons.filter_alt_off_outlined,
                      size: 18,
                    ),

                    label: Text(
                      l10n.todoClearFilters,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Build completion status chip.

  Widget _buildStatusChip({
    required BuildContext context,
    required String label,
    required TodoStatusFilter filter,
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;

    final selected =
        state.statusFilter == filter;

    return ChoiceChip(
      label: Text(label),

      selected: selected,

      showCheckmark: false,

      avatar: Icon(
        icon,
        size: 18,

        color: selected
            ? colors.onSecondaryContainer
            : colors.onSurfaceVariant,
      ),

      onSelected: enabled
          ? (value) {
              if (value) {
                onStatusChanged(filter);
              }
            }
          : null,
    );
  }
}