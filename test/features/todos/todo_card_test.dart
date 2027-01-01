import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/todos/data/models/todo_model.dart';
import 'package:store/features/todos/presentation/widgets/todo_card.dart';

void main() {
  // Create test todo.

  TodoModel createTodo({
    bool completed = false,
    bool isLocal = false,
    String userKey = 'remote:5',
    String title = 'Prepare store report',
  }) {
    return TodoModel(
      recordKey: isLocal ? 'local:todo_1' : 'remote:1',
      remoteId: isLocal ? null : 1,
      userKey: userKey,
      title: title,
      completed: completed,
    );
  }

  final checkboxFinder = find.byType(Checkbox);

  // The menu uses a private enum, so use a predicate.

  final menuFinder = find.byWidgetPredicate(
    (widget) => widget is PopupMenuButton<Object?>,
  );

  // Build todo card.

  Future<void> pumpCard(
    WidgetTester tester, {
    required TodoModel todo,
    String? userName,
    bool isBusy = false,
    bool enabled = true,
    double width = 380,
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
    ValueChanged<bool>? onCompletionChanged,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,

        locale: locale,

        theme: ThemeData(
          brightness: brightness,
          useMaterial3: true,
        ),

        localizationsDelegates:
            AppLocalizations.localizationsDelegates,

        supportedLocales:
            AppLocalizations.supportedLocales,

        home: Scaffold(
          body: SingleChildScrollView(
            child: Center(
              child: SizedBox(
                width: width,

                child: TodoCard(
                  todo: todo,
                  userName: userName,

                  onCompletionChanged:
                      onCompletionChanged ?? (_) {},

                  onEdit: onEdit ?? () {},

                  onDelete: onDelete ?? () {},

                  isBusy: isBusy,
                  enabled: enabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Avoid pumpAndSettle during an active spinner.

    await tester.pump();
  }

  // Get current localization.

  AppLocalizations localizations(
    WidgetTester tester,
  ) {
    return AppLocalizations.of(
      tester.element(
        find.byType(TodoCard),
      ),
    );
  }

  // Open todo actions menu.

  Future<void> openMenu(
    WidgetTester tester,
  ) async {
    await tester.tap(menuFinder);

    await tester.pumpAndSettle();
  }

  group('TodoCard - Assigned user', () {
    // 1. Display todo title and assigned user.

    testWidgets(
      'displays task title and trimmed assigned user name',
      (tester) async {
        final todo = createTodo();

        await pumpCard(
          tester,
          todo: todo,
          userName: '  Ahmed Ali  ',
        );

        final l10n = localizations(tester);

        expect(
          find.text(todo.title),
          findsOneWidget,
        );

        expect(
          find.text(
            '${l10n.todoAssignedUser}: Ahmed Ali',
          ),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.person_outline),
          findsOneWidget,
        );
      },
    );

    // 2. Fall back to remote user ID.

    testWidgets(
      'displays remote user ID when name is unavailable',
      (tester) async {
        await pumpCard(
          tester,
          todo: createTodo(
            userKey: 'remote:5',
          ),
        );

        final l10n = localizations(tester);

        expect(
          find.text(
            '${l10n.todoAssignedUser}: #5',
          ),
          findsOneWidget,
        );
      },
    );

    // 3. Whitespace user name.

    testWidgets(
      'uses remote user ID for whitespace-only name',
      (tester) async {
        await pumpCard(
          tester,
          todo: createTodo(
            userKey: 'remote:8',
          ),
          userName: '   ',
        );

        final l10n = localizations(tester);

        expect(
          find.text(
            '${l10n.todoAssignedUser}: #8',
          ),
          findsOneWidget,
        );
      },
    );

    // 4. Unknown locally assigned user.

    testWidgets(
      'displays unknown user for missing local user name',
      (tester) async {
        await pumpCard(
          tester,
          todo: createTodo(
            isLocal: true,
            userKey: 'local:user_1',
          ),
        );

        final l10n = localizations(tester);

        expect(
          find.text(
            '${l10n.todoAssignedUser}: '
            '${l10n.todoUnknownUser}',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('TodoCard - Task status', () {
    // 5. Pending task.

    testWidgets(
      'displays pending task with unchecked checkbox',
      (tester) async {
        final todo = createTodo();

        await pumpCard(
          tester,
          todo: todo,
        );

        final l10n = localizations(tester);

        expect(
          tester.widget<Checkbox>(
            checkboxFinder,
          ).value,
          isFalse,
        );

        expect(
          find.text(l10n.todoPending),
          findsOneWidget,
        );

        expect(
          find.text(l10n.todoCompleted),
          findsNothing,
        );

        expect(
          find.byIcon(Icons.schedule),
          findsOneWidget,
        );

        expect(
          find.byTooltip(l10n.todoMarkCompleted),
          findsOneWidget,
        );

        final title = tester.widget<Text>(
          find.text(todo.title),
        );

        expect(
          title.style?.decoration,
          TextDecoration.none,
        );

        expect(
          find.text(l10n.todoLocalOnly),
          findsNothing,
        );
      },
    );

    // 6. Completed task.

    testWidgets(
      'displays completed task with line-through title',
      (tester) async {
        final todo = createTodo(
          completed: true,
        );

        await pumpCard(
          tester,
          todo: todo,
        );

        final l10n = localizations(tester);

        expect(
          tester.widget<Checkbox>(
            checkboxFinder,
          ).value,
          isTrue,
        );

        expect(
          find.text(l10n.todoCompleted),
          findsOneWidget,
        );

        expect(
          find.text(l10n.todoPending),
          findsNothing,
        );

        expect(
          find.byIcon(Icons.check_circle_outline),
          findsOneWidget,
        );

        expect(
          find.byTooltip(l10n.todoMarkPending),
          findsOneWidget,
        );

        final title = tester.widget<Text>(
          find.text(todo.title),
        );

        expect(
          title.style?.decoration,
          TextDecoration.lineThrough,
        );
      },
    );

    // 7. Local task badge.

    testWidgets(
      'displays local-only badge for locally created task',
      (tester) async {
        await pumpCard(
          tester,

          todo: createTodo(
            isLocal: true,
            userKey: 'local:user_1',
          ),

          userName: 'Local User',
        );

        final l10n = localizations(tester);

        expect(
          find.text(l10n.todoLocalOnly),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.storage_outlined),
          findsOneWidget,
        );

        expect(
          find.text(
            '${l10n.todoAssignedUser}: Local User',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('TodoCard - Completion actions', () {
    // 8. Mark task as completed.

    testWidgets(
      'invokes completion callback with true',
      (tester) async {
        final changes = <bool>[];

        await pumpCard(
          tester,
          todo: createTodo(),
          onCompletionChanged: changes.add,
        );

        await tester.tap(checkboxFinder);

        await tester.pump();

        expect(
          changes,
          [true],
        );
      },
    );

    // 9. Mark task as pending.

    testWidgets(
      'invokes completion callback with false',
      (tester) async {
        final changes = <bool>[];

        await pumpCard(
          tester,

          todo: createTodo(
            completed: true,
          ),

          onCompletionChanged: changes.add,
        );

        await tester.tap(checkboxFinder);

        await tester.pump();

        expect(
          changes,
          [false],
        );
      },
    );
  });

  group('TodoCard - Actions menu', () {
    // 10. Edit task.

    testWidgets(
      'invokes edit callback from actions menu',
      (tester) async {
        int editCount = 0;
        int deleteCount = 0;

        await pumpCard(
          tester,
          todo: createTodo(),

          onEdit: () {
            editCount++;
          },

          onDelete: () {
            deleteCount++;
          },
        );

        final l10n = localizations(tester);

        await openMenu(tester);

        expect(
          find.text(l10n.edit),
          findsOneWidget,
        );

        expect(
          find.text(l10n.delete),
          findsOneWidget,
        );

        await tester.tap(
          find.text(l10n.edit),
        );

        await tester.pumpAndSettle();

        expect(editCount, 1);
        expect(deleteCount, 0);
      },
    );

    // 11. Delete task.

    testWidgets(
      'invokes delete callback from actions menu',
      (tester) async {
        int editCount = 0;
        int deleteCount = 0;

        await pumpCard(
          tester,
          todo: createTodo(),

          onEdit: () {
            editCount++;
          },

          onDelete: () {
            deleteCount++;
          },
        );

        final l10n = localizations(tester);

        await openMenu(tester);

        await tester.tap(
          find.text(l10n.delete),
        );

        await tester.pumpAndSettle();

        expect(editCount, 0);
        expect(deleteCount, 1);
      },
    );

    // 12. Dismiss actions menu.

    testWidgets(
      'dismisses menu without invoking callbacks',
      (tester) async {
        int editCount = 0;
        int deleteCount = 0;

        await pumpCard(
          tester,
          todo: createTodo(),

          onEdit: () {
            editCount++;
          },

          onDelete: () {
            deleteCount++;
          },
        );

        final l10n = localizations(tester);

        await openMenu(tester);

        Navigator.of(
          tester.element(find.byType(TodoCard)),
        ).pop();

        await tester.pumpAndSettle();

        expect(
          find.text(l10n.edit),
          findsNothing,
        );

        expect(
          find.text(l10n.delete),
          findsNothing,
        );

        expect(editCount, 0);
        expect(deleteCount, 0);
      },
    );
  });

  group('TodoCard - Interaction states', () {
    // 13. Disabled card.

    testWidgets(
      'disables checkbox and actions when card is disabled',
      (tester) async {
        int completionCount = 0;
        int editCount = 0;
        int deleteCount = 0;

        await pumpCard(
          tester,
          todo: createTodo(),
          enabled: false,

          onCompletionChanged: (_) {
            completionCount++;
          },

          onEdit: () {
            editCount++;
          },

          onDelete: () {
            deleteCount++;
          },
        );

        final l10n = localizations(tester);

        expect(
          tester.widget<Checkbox>(
            checkboxFinder,
          ).onChanged,
          isNull,
        );

        expect(
          tester.widget<PopupMenuButton<Object?>>(
            menuFinder,
          ).enabled,
          isFalse,
        );

        await tester.tap(
          checkboxFinder,
          warnIfMissed: false,
        );

        await tester.tap(
          menuFinder,
          warnIfMissed: false,
        );

        await tester.pump();

        expect(completionCount, 0);
        expect(editCount, 0);
        expect(deleteCount, 0);

        expect(
          find.text(l10n.edit),
          findsNothing,
        );

        expect(
          find.text(l10n.delete),
          findsNothing,
        );
      },
    );

    // 14. Busy card.

    testWidgets(
      'displays progress indicator and disables actions',
      (tester) async {
        await pumpCard(
          tester,
          todo: createTodo(),
          isBusy: true,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        expect(
          checkboxFinder,
          findsNothing,
        );

        expect(
          tester.widget<PopupMenuButton<Object?>>(
            menuFinder,
          ).enabled,
          isFalse,
        );

        // Do not call pumpAndSettle while busy.
      },
    );
  });

  group('TodoCard - Localization and appearance', () {
    // 15. Arabic localization.

    testWidgets(
      'displays localized Arabic task with RTL direction',
      (tester) async {
        final todo = createTodo(
          title: 'مراجعة مخزون المتجر',
        );

        await pumpCard(
          tester,
          todo: todo,
          userName: 'أحمد',
          locale: const Locale('ar'),
        );

        final l10n = localizations(tester);

        expect(
          find.text(todo.title),
          findsOneWidget,
        );

        expect(
          find.text(
            '${l10n.todoAssignedUser}: أحمد',
          ),
          findsOneWidget,
        );

        expect(
          find.text(l10n.todoPending),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(
              find.byType(TodoCard),
            ),
          ),
          TextDirection.rtl,
        );
      },
    );

    // 16. Dark theme.

    testWidgets(
      'uses appropriate completed task color in dark theme',
      (tester) async {
        final todo = createTodo(
          completed: true,
        );

        await pumpCard(
          tester,
          todo: todo,
          brightness: Brightness.dark,
        );

        final context = tester.element(
          find.byType(TodoCard),
        );

        final theme = Theme.of(context);

        final title = tester.widget<Text>(
          find.text(todo.title),
        );

        expect(
          theme.brightness,
          Brightness.dark,
        );

        expect(
          title.style?.color,
          theme.colorScheme.onSurfaceVariant,
        );

        expect(
          title.style?.decoration,
          TextDecoration.lineThrough,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    // 17. Narrow layout and long title.

    testWidgets(
      'supports long task titles in narrow layouts',
      (tester) async {
        final todo = createTodo(
          title:
              'Prepare a detailed monthly inventory '
              'report for all products and categories',
          isLocal: true,
        );

        await pumpCard(
          tester,
          todo: todo,
          width: 280,
          userName: 'Store Management Employee',
        );

        expect(
          find.text(todo.title),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });
}