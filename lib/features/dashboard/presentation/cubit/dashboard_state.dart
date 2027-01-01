import 'package:equatable/equatable.dart';

import 'package:store/core/errors/exceptions.dart';

import '../../data/models/dashboard_summary_model.dart';

enum DashboardStatus {
  initial,
  loading,
  success,
  failure,
}

enum DashboardSection {
  products,
  users,
  carts,
  tasks,
}

class DashboardState extends Equatable {
  final DashboardSummaryModel summary;

  final Map<DashboardSection, DashboardStatus> statuses;

  final Map<DashboardSection, ApiErrorType> errors;

  final bool isRefreshing;

  const DashboardState({
    this.summary = const DashboardSummaryModel(),
    this.statuses = const {},
    this.errors = const {},
    this.isRefreshing = false,
  });

  // Get section status.

  DashboardStatus statusOf(
    DashboardSection section,
  ) {
    return statuses[section] ??
        DashboardStatus.initial;
  }

  // Get section error.

  ApiErrorType? errorOf(
    DashboardSection section,
  ) {
    return errors[section];
  }

  // Check whether section data is available.

  bool hasSectionData(
    DashboardSection section,
  ) {
    return switch (section) {
      DashboardSection.products =>
        summary.totalProducts != null &&
            summary.categoryDistribution != null &&
            summary.lowStockProducts != null,

      DashboardSection.users =>
        summary.totalUsers != null,

      DashboardSection.carts =>
        summary.totalCarts != null,

      DashboardSection.tasks =>
        summary.completedTasks != null &&
            summary.pendingTasks != null,
    };
  }

  // Section loading.

  bool isSectionLoading(
    DashboardSection section,
  ) {
    return statusOf(section) ==
        DashboardStatus.loading;
  }

  // Section initial loading.

  bool isSectionInitialLoading(
    DashboardSection section,
  ) {
    final status = statusOf(section);

    return !hasSectionData(section) &&
        (status == DashboardStatus.initial ||
            status == DashboardStatus.loading);
  }

  // Refreshing existing section data.

  bool isSectionRefreshing(
    DashboardSection section,
  ) {
    return hasSectionData(section) &&
        isSectionLoading(section);
  }

  // Section success.

  bool isSectionSuccess(
    DashboardSection section,
  ) {
    return statusOf(section) ==
        DashboardStatus.success;
  }

  // Section failure.

  bool isSectionFailed(
    DashboardSection section,
  ) {
    return statusOf(section) ==
        DashboardStatus.failure;
  }

  // Section contains previously loaded data.

  bool hasStaleSectionData(
    DashboardSection section,
  ) {
    return hasSectionData(section) &&
        isSectionFailed(section);
  }

  // Check whether any section has data.

  bool get hasAnyData {
    return DashboardSection.values.any(
      hasSectionData,
    );
  }

  // Check whether any section is using old data.

  bool get hasStaleData {
    return DashboardSection.values.any(
      hasStaleSectionData,
    );
  }

  // Overall loading.

  bool get isLoading {
    return DashboardSection.values.any(
      isSectionLoading,
    );
  }

  // Initial loading without data.

  bool get isInitialLoading {
    return !hasAnyData &&
        DashboardSection.values.any(
          isSectionInitialLoading,
        );
  }

  // Initial state.

  bool get isInitial {
    return DashboardSection.values.every(
      (section) =>
          statusOf(section) ==
          DashboardStatus.initial,
    );
  }

  // Check whether any section has failed.

  bool get hasAnyError {
    return DashboardSection.values.any(
      isSectionFailed,
    );
  }

  // All sections failed and no previous data exists.

  bool get hasFullError {
    return !hasAnyData &&
        DashboardSection.values.every(
          isSectionFailed,
        );
  }

  // Partial failure or failure with previous data.

  bool get hasPartialError {
    return hasAnyError && !hasFullError;
  }

  // All sections loaded successfully.

  bool get isFullyLoaded {
    return DashboardSection.values.every(
      isSectionSuccess,
    );
  }

  // Get failed sections.

  List<DashboardSection> get failedSections {
    return List<DashboardSection>.unmodifiable(
      DashboardSection.values.where(
        isSectionFailed,
      ),
    );
  }

  // Update a single section.

  DashboardState updateSection({
    required DashboardSection section,
    required DashboardStatus status,
    ApiErrorType? error,
    DashboardSummaryModel? summary,
  }) {
    final updatedStatuses =
        Map<DashboardSection, DashboardStatus>.from(
      statuses,
    );

    final updatedErrors =
        Map<DashboardSection, ApiErrorType>.from(
      errors,
    );

    updatedStatuses[section] = status;

    if (status == DashboardStatus.failure) {
      updatedErrors[section] =
          error ?? ApiErrorType.unknown;
    } else {
      updatedErrors.remove(section);
    }

    return copyWith(
      summary: summary,
      statuses: updatedStatuses,
      errors: updatedErrors,
    );
  }

  // Copy state.

  DashboardState copyWith({
    DashboardSummaryModel? summary,
    Map<DashboardSection, DashboardStatus>? statuses,
    Map<DashboardSection, ApiErrorType>? errors,
    bool? isRefreshing,
  }) {
    return DashboardState(
      summary: summary ?? this.summary,

      statuses:
          Map<DashboardSection, DashboardStatus>
              .unmodifiable(
        statuses ?? this.statuses,
      ),

      errors:
          Map<DashboardSection, ApiErrorType>
              .unmodifiable(
        errors ?? this.errors,
      ),

      isRefreshing:
          isRefreshing ?? this.isRefreshing,
    );
  }

  @override
  List<Object?> get props => [
        summary,
        statuses,
        errors,
        isRefreshing,
      ];
}
