import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';
import 'package:store/features/dashboard/presentation/cubit/dashboard_state.dart';
import 'package:store/features/dashboard/presentation/widgets/summary_card.dart';

void main() {
  const title = 'Products';
  const accentColor = Colors.blue;
  const cardIcon = Icons.inventory_2_outlined;

  // Build summary card inside a localized application.

  Future<void> pumpCard(
    WidgetTester tester, {
    int? value,
    DashboardStatus status = DashboardStatus.success,
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
    VoidCallback? onTap,
    VoidCallback? onRetry,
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
          body: Center(
            child: SizedBox(
              width: 320,

              child: SummaryCard(
                title: title,
                value: value,
                icon: cardIcon,
                color: accentColor,
                status: status,
                onTap: onTap,
                onRetry: onRetry,
              ),
            ),
          ),
        ),
      ),
    );

    // Do not use pumpAndSettle with an active
    // indeterminate progress indicator.

    await tester.pump();
  }

  // Get current localization.

  AppLocalizations localizations(
    WidgetTester tester,
  ) {
    return AppLocalizations.of(
      tester.element(find.byType(SummaryCard)),
    );
  }

  group('SummaryCard - Statistics', () {
    // 1. Display title, icon and English number.

    testWidgets(
      'displays statistics in English',
      (tester) async {
        await pumpCard(
          tester,
          value: 12345,
        );

        expect(
          find.text(title),
          findsOneWidget,
        );

        expect(
          find.text('12,345'),
          findsOneWidget,
        );

        expect(
          find.byIcon(cardIcon),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(find.byType(SummaryCard)),
          ),
          TextDirection.ltr,
        );

        expect(
          find.byType(LinearProgressIndicator),
          findsNothing,
        );
      },
    );

    // 2. Arabic localization.

    testWidgets(
      'formats statistics using Arabic locale',
      (tester) async {
        await pumpCard(
          tester,
          value: 12345,
          locale: const Locale('ar'),
        );

        final formattedValue =
            NumberFormat.decimalPattern('ar')
                .format(12345);

        expect(
          find.text(formattedValue),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(find.byType(SummaryCard)),
          ),
          TextDirection.rtl,
        );
      },
    );

    // 3. Zero is a valid statistics value.

    testWidgets(
      'displays zero instead of unavailable data',
      (tester) async {
        await pumpCard(
          tester,
          value: 0,
        );

        expect(
          find.text('0'),
          findsOneWidget,
        );

        expect(
          find.text('—'),
          findsNothing,
        );
      },
    );

    // 4. Missing statistics.

    testWidgets(
      'displays unavailable data placeholder',
      (tester) async {
        await pumpCard(
          tester,
          value: null,
        );

        final l10n = localizations(tester);

        final placeholder = find.text('—');

        expect(
          placeholder,
          findsOneWidget,
        );

        expect(
          tester.widget<Text>(placeholder).semanticsLabel,
          l10n.noData,
        );

        expect(
          find.byType(LinearProgressIndicator),
          findsNothing,
        );
      },
    );
  });

  group('SummaryCard - Loading states', () {
    // 5. Initial loading.

    testWidgets(
      'displays loading skeleton in initial state',
      (tester) async {
        await pumpCard(
          tester,
          status: DashboardStatus.initial,
        );

        final l10n = localizations(tester);

        expect(
          find.byType(LinearProgressIndicator),
          findsOneWidget,
        );

        expect(
          find.byType(FractionallySizedBox),
          findsOneWidget,
        );

        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == l10n.loading,
          ),
          findsOneWidget,
        );

        expect(
          find.text('—'),
          findsNothing,
        );
      },
    );

    // 6. Loading without previous statistics.

    testWidgets(
      'displays loading indicator without previous data',
      (tester) async {
        await pumpCard(
          tester,
          status: DashboardStatus.loading,
        );

        expect(
          find.byType(LinearProgressIndicator),
          findsOneWidget,
        );

        expect(
          find.byType(FractionallySizedBox),
          findsOneWidget,
        );

        expect(
          find.text(title),
          findsOneWidget,
        );

        expect(
          find.text('—'),
          findsNothing,
        );
      },
    );

    // 7. Refresh while retaining previous statistics.

    testWidgets(
      'retains existing statistics during refresh',
      (tester) async {
        await pumpCard(
          tester,
          value: 125,
          status: DashboardStatus.loading,
        );

        final l10n = localizations(tester);

        expect(
          find.text('125'),
          findsOneWidget,
        );

        expect(
          find.byType(LinearProgressIndicator),
          findsOneWidget,
        );

        expect(
          find.byType(FractionallySizedBox),
          findsNothing,
        );

        expect(
          find.text(l10n.dashboardStaleData),
          findsNothing,
        );
      },
    );
  });

  group('SummaryCard - Error states', () {
    // 8. Error without previous statistics.

    testWidgets(
      'displays error and retry without previous data',
      (tester) async {
        await pumpCard(
          tester,
          status: DashboardStatus.failure,
          onRetry: () {},
        );

        final l10n = localizations(tester);

        expect(
          find.byIcon(Icons.warning_amber_rounded),
          findsOneWidget,
        );

        expect(
          find.text('—'),
          findsOneWidget,
        );

        expect(
          find.text(l10n.retry),
          findsOneWidget,
        );

        expect(
          find.text(l10n.dashboardStaleData),
          findsNothing,
        );

        expect(
          find.byType(LinearProgressIndicator),
          findsNothing,
        );
      },
    );

    // 9. Error with previously loaded statistics.

    testWidgets(
      'retains stale statistics after refresh failure',
      (tester) async {
        await pumpCard(
          tester,
          value: 125,
          status: DashboardStatus.failure,
          onRetry: () {},
        );

        final l10n = localizations(tester);

        expect(
          find.text('125'),
          findsOneWidget,
        );

        expect(
          find.text(l10n.dashboardStaleData),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.warning_amber_rounded),
          findsOneWidget,
        );

        expect(
          find.text(l10n.retry),
          findsOneWidget,
        );

        expect(
          find.text('—'),
          findsNothing,
        );
      },
    );

    // 10. Error without retry callback.

    testWidgets(
      'hides retry button when callback is unavailable',
      (tester) async {
        await pumpCard(
          tester,
          status: DashboardStatus.failure,
        );

        final l10n = localizations(tester);

        expect(
          find.byIcon(Icons.warning_amber_rounded),
          findsOneWidget,
        );

        expect(
          find.text(l10n.retry),
          findsNothing,
        );

        expect(
          find.byType(TextButton),
          findsNothing,
        );
      },
    );
  });

  group('SummaryCard - User interactions', () {
    // 11. Card navigation.

    testWidgets(
      'invokes navigation callback when tapped',
      (tester) async {
        int tapCount = 0;

        await pumpCard(
          tester,
          value: 50,
          onTap: () {
            tapCount++;
          },
        );

        expect(
          find.byIcon(Icons.arrow_forward_ios_rounded),
          findsOneWidget,
        );

        await tester.tap(
          find.text(title),
        );

        await tester.pump();

        expect(tapCount, 1);
      },
    );

    // 12. Non-interactive card.

    testWidgets(
      'hides navigation arrow without tap callback',
      (tester) async {
        await pumpCard(
          tester,
          value: 50,
        );

        expect(
          find.byIcon(Icons.arrow_forward_ios_rounded),
          findsNothing,
        );

        final inkWell = tester.widget<InkWell>(
          find.descendant(
            of: find.byType(SummaryCard),
            matching: find.byType(InkWell),
          ),
        );

        expect(
          inkWell.onTap,
          isNull,
        );
      },
    );

    // 13. Retry must not trigger navigation.

    testWidgets(
      'invokes retry without triggering navigation',
      (tester) async {
        int retryCount = 0;
        int tapCount = 0;

        await pumpCard(
          tester,
          value: 50,
          status: DashboardStatus.failure,
          onTap: () {
            tapCount++;
          },
          onRetry: () {
            retryCount++;
          },
        );

        final l10n = localizations(tester);

        await tester.tap(
          find.widgetWithText(
            TextButton,
            l10n.retry,
          ),
        );

        await tester.pump();

        expect(retryCount, 1);
        expect(tapCount, 0);
      },
    );
  });

  group('SummaryCard - Theme', () {
    // 14. Light theme.

    testWidgets(
      'uses original accent color in light theme',
      (tester) async {
        await pumpCard(
          tester,
          value: 100,
          brightness: Brightness.light,
        );

        final icon = tester.widget<Icon>(
          find.byIcon(cardIcon),
        );

        expect(
          icon.color,
          accentColor,
        );
      },
    );

    // 15. Dark theme.

    testWidgets(
      'adjusts accent color in dark theme',
      (tester) async {
        await pumpCard(
          tester,
          value: 100,
          brightness: Brightness.dark,
        );

        final icon = tester.widget<Icon>(
          find.byIcon(cardIcon),
        );

        final expectedColor = Color.lerp(
          accentColor,
          Colors.white,
          0.3,
        );

        expect(
          icon.color,
          expectedColor,
        );

        expect(
          find.text('100'),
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