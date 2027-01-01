import 'package:equatable/equatable.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/models/cart_model.dart';
import '../../data/models/cart_draft_model.dart';

enum CartsStatus {
  initial,
  loading,
  success,
  failure,
}

class CartsState extends Equatable {
  final CartsStatus remoteStatus;
  final CartsStatus draftsStatus;

  final List<CartModel> remoteCarts;
  final List<CartDraftModel> drafts;

  final int remoteTotal;
  final int remoteNextSkip;

  final int? remoteUserId;
  final CartDraftStatus? draftFilter;

  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshingRemote;
  final bool isRefreshingDrafts;

  final Set<int> deletingDraftIds;

  final ApiErrorType? remoteErrorType;
  final ApiErrorType? draftsErrorType;
  final ApiErrorType? loadMoreErrorType;
  final ApiErrorType? deleteErrorType;

  final int? deleteErrorId;

  CartsState({
    this.remoteStatus = CartsStatus.initial,
    this.draftsStatus = CartsStatus.initial,
    List<CartModel> remoteCarts = const [],
    List<CartDraftModel> drafts = const [],
    this.remoteTotal = 0,
    this.remoteNextSkip = 0,
    this.remoteUserId,
    this.draftFilter,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isRefreshingRemote = false,
    this.isRefreshingDrafts = false,
    Set<int> deletingDraftIds = const {},
    this.remoteErrorType,
    this.draftsErrorType,
    this.loadMoreErrorType,
    this.deleteErrorType,
    this.deleteErrorId,
  })  : remoteCarts = List.unmodifiable(remoteCarts),
        drafts = List.unmodifiable(drafts),
        deletingDraftIds =
            Set.unmodifiable(deletingDraftIds);

  bool isDeletingDraft(int id) {
    return deletingDraftIds.contains(id);
  }

  CartsState copyWith({
    CartsStatus? remoteStatus,
    CartsStatus? draftsStatus,
    List<CartModel>? remoteCarts,
    List<CartDraftModel>? drafts,
    int? remoteTotal,
    int? remoteNextSkip,
    int? remoteUserId,
    CartDraftStatus? draftFilter,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isRefreshingRemote,
    bool? isRefreshingDrafts,
    Set<int>? deletingDraftIds,
    ApiErrorType? remoteErrorType,
    ApiErrorType? draftsErrorType,
    ApiErrorType? loadMoreErrorType,
    ApiErrorType? deleteErrorType,
    int? deleteErrorId,
    bool clearRemoteUserId = false,
    bool clearDraftFilter = false,
    bool clearRemoteError = false,
    bool clearDraftsError = false,
    bool clearLoadMoreError = false,
    bool clearDeleteError = false,
  }) {
    return CartsState(
      remoteStatus: remoteStatus ?? this.remoteStatus,
      draftsStatus: draftsStatus ?? this.draftsStatus,
      remoteCarts: remoteCarts ?? this.remoteCarts,
      drafts: drafts ?? this.drafts,
      remoteTotal: remoteTotal ?? this.remoteTotal,
      remoteNextSkip:
          remoteNextSkip ?? this.remoteNextSkip,

      remoteUserId: clearRemoteUserId
          ? null
          : remoteUserId ?? this.remoteUserId,

      draftFilter: clearDraftFilter
          ? null
          : draftFilter ?? this.draftFilter,

      hasMore: hasMore ?? this.hasMore,
      isLoadingMore:
          isLoadingMore ?? this.isLoadingMore,
      isRefreshingRemote:
          isRefreshingRemote ?? this.isRefreshingRemote,
      isRefreshingDrafts:
          isRefreshingDrafts ?? this.isRefreshingDrafts,
      deletingDraftIds:
          deletingDraftIds ?? this.deletingDraftIds,

      remoteErrorType: clearRemoteError
          ? null
          : remoteErrorType ?? this.remoteErrorType,

      draftsErrorType: clearDraftsError
          ? null
          : draftsErrorType ?? this.draftsErrorType,

      loadMoreErrorType: clearLoadMoreError
          ? null
          : loadMoreErrorType ?? this.loadMoreErrorType,

      deleteErrorType: clearDeleteError
          ? null
          : deleteErrorType ?? this.deleteErrorType,

      deleteErrorId: clearDeleteError
          ? null
          : deleteErrorId ?? this.deleteErrorId,
    );
  }

  @override
  List<Object?> get props => [
        remoteStatus,
        draftsStatus,
        remoteCarts,
        drafts,
        remoteTotal,
        remoteNextSkip,
        remoteUserId,
        draftFilter,
        hasMore,
        isLoadingMore,
        isRefreshingRemote,
        isRefreshingDrafts,
        deletingDraftIds,
        remoteErrorType,
        draftsErrorType,
        loadMoreErrorType,
        deleteErrorType,
        deleteErrorId,
      ];
}