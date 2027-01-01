import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/dao/cart_draft_dao.dart';
import '../../data/models/cart_draft_model.dart';
import '../../data/models/cart_model.dart';
import '../../data/repositories/carts_repository.dart';

import 'carts_state.dart';

class CartsCubit extends Cubit<CartsState> {
  final CartsRepository _repository;

  static const int _pageSize = 20;

  CancelToken? _remoteToken;

  int _draftsRequestId = 0;

  CartsCubit(this._repository)
      : super(CartsState());

  // Load remote carts and local drafts concurrently.
  Future<void> initialize() async {
    await Future.wait<void>([
      loadRemoteCarts(),
      loadDrafts(),
    ]);
  }

  // Refresh both sections.
  Future<void> refreshAll() async {
    await Future.wait<void>([
      refreshRemote(),
      refreshDrafts(),
    ]);
  }

  // Refresh remote carts.
  Future<void> refreshRemote() {
    return loadRemoteCarts(
      keepExisting:
          state.remoteStatus == CartsStatus.success,
    );
  }

  // Refresh local drafts.
  Future<void> refreshDrafts() {
    return loadDrafts(
      keepExisting:
          state.draftsStatus == CartsStatus.success,
    );
  }

  // Load first page of remote carts.
  Future<void> loadRemoteCarts({
    bool keepExisting = false,
  }) async {
    if (isClosed) return;

    _cancelRemoteRequest();

    final token = CancelToken();
    _remoteToken = token;

    if (keepExisting) {
      emit(
        state.copyWith(
          isRefreshingRemote: true,
          isLoadingMore: false,
          clearRemoteError: true,
          clearLoadMoreError: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          remoteStatus: CartsStatus.loading,
          remoteCarts: const [],
          remoteTotal: 0,
          remoteNextSkip: 0,
          hasMore: false,
          isLoadingMore: false,
          isRefreshingRemote: false,
          clearRemoteError: true,
          clearLoadMoreError: true,
        ),
      );
    }

    try {
      final page = await _repository.fetchRemoteCarts(
        limit: _pageSize,
        skip: 0,
        userId: state.remoteUserId,
        cancelToken: token,
      );

      if (!_isCurrentRemoteRequest(token)) return;

      emit(
        state.copyWith(
          remoteStatus: CartsStatus.success,
          remoteCarts: page.carts,
          remoteTotal: page.total,
          remoteNextSkip: page.nextSkip,
          hasMore: page.hasMore,
          isLoadingMore: false,
          isRefreshingRemote: false,
          clearRemoteError: true,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentRemoteRequest(token)) return;

      emit(
        state.copyWith(
          remoteStatus: keepExisting
              ? CartsStatus.success
              : CartsStatus.failure,
          isRefreshingRemote: false,
          isLoadingMore: false,
          remoteErrorType: _mapError(error),
        ),
      );
    }
  }

  // Load more remote carts.
  Future<void> loadMoreRemote() async {
    if (isClosed ||
        state.remoteStatus != CartsStatus.success ||
        state.isLoadingMore ||
        state.isRefreshingRemote ||
        !state.hasMore) {
      return;
    }

    _cancelRemoteRequest();

    final token = CancelToken();
    _remoteToken = token;

    final offset = state.remoteNextSkip;

    emit(
      state.copyWith(
        isLoadingMore: true,
        clearLoadMoreError: true,
      ),
    );

    try {
      final page = await _repository.fetchRemoteCarts(
        limit: _pageSize,
        skip: offset,
        userId: state.remoteUserId,
        cancelToken: token,
      );

      if (!_isCurrentRemoteRequest(token)) return;

      final merged = <int, CartModel>{
        for (final cart in state.remoteCarts)
          cart.id: cart,

        for (final cart in page.carts)
          cart.id: cart,
      };

      emit(
        state.copyWith(
          remoteCarts: merged.values.toList(),
          remoteTotal: page.total,
          remoteNextSkip: page.nextSkip,
          hasMore:
              page.hasMore && page.nextSkip > offset,
          isLoadingMore: false,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentRemoteRequest(token)) return;

      emit(
        state.copyWith(
          isLoadingMore: false,
          loadMoreErrorType: _mapError(error),
        ),
      );
    }
  }

  // Filter remote carts by user.
  Future<void> setRemoteUserFilter(int? userId) {
    if (isClosed || state.remoteUserId == userId) {
      return Future<void>.value();
    }

    emit(
      state.copyWith(
        remoteUserId: userId,
        clearRemoteUserId: userId == null,
      ),
    );

    return loadRemoteCarts();
  }

  // Load local cart drafts.
  Future<void> loadDrafts({
    bool keepExisting = false,
  }) async {
    if (isClosed) return;

    final requestId = ++_draftsRequestId;

    if (keepExisting) {
      emit(
        state.copyWith(
          isRefreshingDrafts: true,
          clearDraftsError: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          draftsStatus: CartsStatus.loading,
          drafts: const [],
          isRefreshingDrafts: false,
          clearDraftsError: true,
        ),
      );
    }

    try {
      final drafts = await _repository.getDrafts(
        status: state.draftFilter,
      );

      if (isClosed ||
          requestId != _draftsRequestId) {
        return;
      }

      emit(
        state.copyWith(
          draftsStatus: CartsStatus.success,
          drafts: drafts,
          isRefreshingDrafts: false,
          clearDraftsError: true,
        ),
      );
    } catch (error) {
      if (isClosed ||
          requestId != _draftsRequestId) {
        return;
      }

      emit(
        state.copyWith(
          draftsStatus: keepExisting
              ? CartsStatus.success
              : CartsStatus.failure,
          isRefreshingDrafts: false,
          draftsErrorType: _mapError(error),
        ),
      );
    }
  }

  // Filter drafts by their status.
  Future<void> setDraftFilter(
    CartDraftStatus? status,
  ) {
    if (isClosed || state.draftFilter == status) {
      return Future<void>.value();
    }

    emit(
      state.copyWith(
        draftFilter: status,
        clearDraftFilter: status == null,
      ),
    );

    return loadDrafts();
  }

  // Delete a local cart draft.
  Future<bool> deleteDraft(int cartId) async {
    if (isClosed || state.isDeletingDraft(cartId)) {
      return false;
    }

    emit(
      state.copyWith(
        deletingDraftIds: {
          ...state.deletingDraftIds,
          cartId,
        },
        clearDeleteError: true,
      ),
    );

    try {
      await _repository.deleteDraft(cartId);

      if (isClosed) return true;

      final deletingIds = {
        ...state.deletingDraftIds,
      }..remove(cartId);

      final drafts = state.drafts
          .where((draft) => draft.id != cartId)
          .toList();

      emit(
        state.copyWith(
          drafts: drafts,
          deletingDraftIds: deletingIds,
          clearDeleteError: true,
        ),
      );

      await refreshDrafts();

      return true;
    } catch (error) {
      if (isClosed) return false;

      final deletingIds = {
        ...state.deletingDraftIds,
      }..remove(cartId);

      emit(
        state.copyWith(
          deletingDraftIds: deletingIds,
          deleteErrorType: _mapError(error),
          deleteErrorId: cartId,
        ),
      );

      return false;
    }
  }

  void clearDeleteError() {
    if (isClosed) return;

    emit(
      state.copyWith(
        clearDeleteError: true,
      ),
    );
  }

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    if (error is CartDraftValidationException) {
      return ApiErrorType.validation;
    }

    return ApiErrorType.unknown;
  }

  bool _isCurrentRemoteRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_remoteToken, token);
  }

  void _cancelRemoteRequest() {
    _remoteToken?.cancel();
    _remoteToken = null;
  }

  @override
  Future<void> close() {
    _cancelRemoteRequest();

    _draftsRequestId++;

    return super.close();
  }
}