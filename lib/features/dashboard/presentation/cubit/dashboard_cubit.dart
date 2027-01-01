import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/errors/exceptions.dart';

import '../../data/models/dashboard_summary_model.dart';
import '../../data/repositories/dashboard_repository.dart';

import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  final DashboardRepository dashboardRepository;

  final Map<DashboardSection, Future<void>>
      _activeRequests = {};

  Future<void>? _refreshRequest;

  DashboardCubit({
    required this.dashboardRepository,
  }) : super(const DashboardState());

  // Load all dashboard sections in parallel.

  Future<void> loadDashboard() async {
    if (isClosed) return;

    await Future.wait<void>([
      loadProducts(),
      loadUsers(),
      loadCarts(),
      loadTasks(),
    ]);
  }

  // Products statistics.

  Future<void> loadProducts() {
    return _loadSection(
      section: DashboardSection.products,
      loader: dashboardRepository.getProductsSummary,
    );
  }

  // Users statistics.

  Future<void> loadUsers() {
    return _loadSection(
      section: DashboardSection.users,

      loader: () async {
        final count =
            await dashboardRepository.getUsersCount();

        return DashboardSummaryModel(
          totalUsers: count,
        );
      },
    );
  }

  // Carts statistics.

  Future<void> loadCarts() {
    return _loadSection(
      section: DashboardSection.carts,

      loader: () async {
        final count =
            await dashboardRepository.getCartsCount();

        return DashboardSummaryModel(
          totalCarts: count,
        );
      },
    );
  }

  // Tasks statistics.

  Future<void> loadTasks() {
    return _loadSection(
      section: DashboardSection.tasks,
      loader: dashboardRepository.getTasksSummary,
    );
  }

  // Prevent duplicate requests.

  Future<void> _loadSection({
    required DashboardSection section,
    required Future<DashboardSummaryModel>
        Function() loader,
  }) {
    if (isClosed) {
      return Future<void>.value();
    }

    final activeRequest =
        _activeRequests[section];

    if (activeRequest != null) {
      return activeRequest;
    }

    final request = Future<void>.microtask(
      () => _executeSection(
        section: section,
        loader: loader,
      ),
    ).whenComplete(() {
      _activeRequests.remove(section);
    });

    _activeRequests[section] = request;

    return request;
  }

  // Execute a section request.

  Future<void> _executeSection({
    required DashboardSection section,
    required Future<DashboardSummaryModel>
        Function() loader,
  }) async {
    if (isClosed) return;

    emit(
      state.updateSection(
        section: section,
        status: DashboardStatus.loading,
      ),
    );

    try {
      final result = await loader();

      if (isClosed) return;

      final updatedSummary = _mergeSummary(
        section,
        result,
      );

      emit(
        state.updateSection(
          section: section,
          status: DashboardStatus.success,
          summary: updatedSummary,
        ),
      );
    } on ApiException catch (error) {
      if (isClosed) return;

      emit(
        state.updateSection(
          section: section,
          status: DashboardStatus.failure,
          error: error.type,
        ),
      );
    } catch (_) {
      if (isClosed) return;

      emit(
        state.updateSection(
          section: section,
          status: DashboardStatus.failure,
          error: ApiErrorType.unknown,
        ),
      );
    }
  }

  // Merge the latest section result.

  DashboardSummaryModel _mergeSummary(
    DashboardSection section,
    DashboardSummaryModel result,
  ) {
    final current = state.summary;

    switch (section) {
      case DashboardSection.products:
        return current.copyWith(
          totalProducts: result.totalProducts,
          lowStockProducts: result.lowStockProducts,
          categoryDistribution:
              result.categoryDistribution,
        );

      case DashboardSection.users:
        return current.copyWith(
          totalUsers: result.totalUsers,
        );

      case DashboardSection.carts:
        return current.copyWith(
          totalCarts: result.totalCarts,
        );

      case DashboardSection.tasks:
        return current.copyWith(
          completedTasks: result.completedTasks,
          pendingTasks: result.pendingTasks,
        );
    }
  }

  // Refresh a section after returning from another screen.
  // Wait for any previous request before loading fresh data.

  Future<void> refreshSection(
    DashboardSection section,
  ) async {
    if (isClosed) return;

    final activeRequest =
        _activeRequests[section];

    if (activeRequest != null) {
      await activeRequest;
    }

    if (isClosed) return;

    await retrySection(section);
  }

  // Prevent duplicate full refresh operations.

  Future<void> refreshDashboard() {
    if (isClosed) {
      return Future<void>.value();
    }

    final activeRefresh =
        _refreshRequest;

    if (activeRefresh != null) {
      return activeRefresh;
    }

    final request = Future<void>.microtask(
      _executeRefresh,
    ).whenComplete(() {
      _refreshRequest = null;
    });

    _refreshRequest = request;

    return request;
  }

  // Execute full dashboard refresh.

  Future<void> _executeRefresh() async {
    if (isClosed) return;

    emit(
      state.copyWith(
        isRefreshing: true,
      ),
    );

    try {
      await loadDashboard();
    } finally {
      if (!isClosed) {
        emit(
          state.copyWith(
            isRefreshing: false,
          ),
        );
      }
    }
  }

  // Retry a specific section.

  Future<void> retrySection(
    DashboardSection section,
  ) {
    if (isClosed) {
      return Future<void>.value();
    }

    return switch (section) {
      DashboardSection.products => loadProducts(),
      DashboardSection.users => loadUsers(),
      DashboardSection.carts => loadCarts(),
      DashboardSection.tasks => loadTasks(),
    };
  }

  // Retry failed sections only.

  Future<void> retryFailedSections() async {
    if (isClosed) return;

    final failedSections = DashboardSection.values
        .where(
          (section) =>
              state.isSectionFailed(section),
        )
        .toList();

    await Future.wait<void>(
      failedSections.map(retrySection),
    );
  }
}