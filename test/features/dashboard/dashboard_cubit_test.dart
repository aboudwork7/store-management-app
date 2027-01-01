import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:store/features/dashboard/data/repositories/dashboard_repository.dart';

import 'package:store/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:store/features/dashboard/presentation/cubit/dashboard_state.dart';

class MockDashboardRepository extends Mock
    implements DashboardRepository {}

void main() {
  late MockDashboardRepository repository;

  late DashboardCubit cubit;

  setUp(() {
    repository = MockDashboardRepository();

    cubit = DashboardCubit(
      dashboardRepository: repository,
    );

    when(
      () => repository.getProductsSummary(),
    ).thenAnswer(
      (_) async => const DashboardSummaryModel(
        totalProducts: 194,

        categoryDistribution: {
          'beauty': 50,
          'groceries': 144,
        },

        lowStockProducts: [],
      ),
    );

    when(
      () => repository.getUsersCount(),
    ).thenAnswer(
      (_) async => 208,
    );

    when(
      () => repository.getCartsCount(),
    ).thenAnswer(
      (_) async => 210,
    );

    when(
      () => repository.getTasksSummary(),
    ).thenAnswer(
      (_) async => const DashboardSummaryModel(
        completedTasks: 160,
        pendingTasks: 90,
      ),
    );
  });

  tearDown(() async {
    await cubit.close();
  });

  group('DashboardCubit', () {
    // Test 1: Initial state.

    test('initial state is correct', () {
      expect(
        cubit.state.isInitial,
        isTrue,
      );

      expect(
        cubit.state.hasAnyData,
        isFalse,
      );

      expect(
        cubit.state.summary.totalProducts,
        isNull,
      );
    });

    // Test 2: Successful dashboard loading.

    test('loads all dashboard sections', () async {
      await cubit.loadDashboard();

      final state = cubit.state;

      expect(state.isFullyLoaded, isTrue);

      expect(state.summary.totalProducts, 194);

      expect(state.summary.totalUsers, 208);

      expect(state.summary.totalCarts, 210);

      expect(state.summary.completedTasks, 160);

      expect(state.summary.pendingTasks, 90);

      expect(state.summary.totalTasks, 250);

      expect(
        state.summary.taskCompletionRate,
        64.0,
      );

      expect(state.hasAnyError, isFalse);
    });

    // Test 3: Partial dashboard failure.

    test(
      'keeps successful sections when one fails',
      () async {
        when(
          () => repository.getUsersCount(),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.connection,
          ),
        );

        await cubit.loadDashboard();

        expect(
          cubit.state.hasPartialError,
          isTrue,
        );

        expect(
          cubit.state.hasFullError,
          isFalse,
        );

        expect(
          cubit.state.summary.totalUsers,
          isNull,
        );

        expect(
          cubit.state.summary.totalProducts,
          194,
        );

        expect(
          cubit.state.errorOf(
            DashboardSection.users,
          ),
          ApiErrorType.connection,
        );
      },
    );

    // Test 4: Duplicate request prevention.

    test(
      'reuses an active section request',
      () async {
        final completer = Completer<int>();

        when(
          () => repository.getUsersCount(),
        ).thenAnswer(
          (_) => completer.future,
        );

        final firstRequest = cubit.loadUsers();

        final secondRequest = cubit.loadUsers();

        expect(
          identical(
            firstRequest,
            secondRequest,
          ),
          isTrue,
        );

        completer.complete(208);

        await Future.wait<void>([
          firstRequest,
          secondRequest,
        ]);

        verify(
          () => repository.getUsersCount(),
        ).called(1);

        expect(
          cubit.state.summary.totalUsers,
          208,
        );
      },
    );

    // Test 5: Fresh data after an active request.

    test(
      'refreshes data after previous request completes',
      () async {
        final completer = Completer<int>();

        int requestCount = 0;

        when(
          () => repository.getUsersCount(),
        ).thenAnswer((_) {
          requestCount++;

          if (requestCount == 1) {
            return completer.future;
          }

          return Future<int>.value(209);
        });

        final initialRequest = cubit.loadUsers();

        final refreshRequest = cubit.refreshSection(
          DashboardSection.users,
        );

        completer.complete(208);

        await Future.wait<void>([
          initialRequest,
          refreshRequest,
        ]);

        expect(
          cubit.state.summary.totalUsers,
          209,
        );

        verify(
          () => repository.getUsersCount(),
        ).called(2);
      },
    );

    // Test 6: Preserve previous statistics.

    test(
      'preserves previous data when refresh fails',
      () async {
        await cubit.loadUsers();

        when(
          () => repository.getUsersCount(),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.timeout,
          ),
        );

        await cubit.refreshSection(
          DashboardSection.users,
        );

        expect(
          cubit.state.summary.totalUsers,
          208,
        );

        expect(
          cubit.state.hasStaleSectionData(
            DashboardSection.users,
          ),
          isTrue,
        );

        expect(
          cubit.state.errorOf(
            DashboardSection.users,
          ),
          ApiErrorType.timeout,
        );
      },
    );

    // Test 7: Retry failed sections only.

    test(
      'retries only failed sections',
      () async {
        when(
          () => repository.getUsersCount(),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.connection,
          ),
        );

        await cubit.loadDashboard();

        when(
          () => repository.getUsersCount(),
        ).thenAnswer(
          (_) async => 209,
        );

        await cubit.retryFailedSections();

        expect(
          cubit.state.summary.totalUsers,
          209,
        );

        expect(
          cubit.state.hasAnyError,
          isFalse,
        );

        expect(
          cubit.state.isFullyLoaded,
          isTrue,
        );

        verify(
          () => repository.getUsersCount(),
        ).called(2);

        verify(
          () => repository.getProductsSummary(),
        ).called(1);

        verify(
          () => repository.getCartsCount(),
        ).called(1);

        verify(
          () => repository.getTasksSummary(),
        ).called(1);
      },
    );

    // Test 8: Duplicate full refresh prevention.

    test(
      'reuses an active dashboard refresh',
      () async {
        final firstRefresh =
            cubit.refreshDashboard();

        final secondRefresh =
            cubit.refreshDashboard();

        expect(
          identical(
            firstRefresh,
            secondRefresh,
          ),
          isTrue,
        );

        await Future.wait<void>([
          firstRefresh,
          secondRefresh,
        ]);

        expect(
          cubit.state.isRefreshing,
          isFalse,
        );

        expect(
          cubit.state.isFullyLoaded,
          isTrue,
        );

        verify(
          () => repository.getUsersCount(),
        ).called(1);

        verify(
          () => repository.getProductsSummary(),
        ).called(1);

        verify(
          () => repository.getCartsCount(),
        ).called(1);

        verify(
          () => repository.getTasksSummary(),
        ).called(1);
      },
    );
  });
}