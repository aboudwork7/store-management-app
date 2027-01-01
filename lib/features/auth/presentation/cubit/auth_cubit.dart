import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/auth/data/repositories/auth_repository.dart';

import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository authRepository;

  int _operationId = 0;
  bool _isLoggingOut = false;

  AuthCubit({
    required this.authRepository,
  }) : super(const AuthInitial());

  bool _isCurrentOperation(int operationId) {
    return !isClosed && operationId == _operationId;
  }

  // Restore stored session

  Future<void> restoreSession() async {
    if (isClosed ||
        _isLoggingOut ||
        state is AuthCheckingSession ||
        state is AuthLoading) {
      return;
    }

    final operationId = ++_operationId;

    emit(const AuthCheckingSession());

    try {
      final user = await authRepository.restoreSession();

      if (!_isCurrentOperation(operationId)) return;

      if (user != null) {
        emit(AuthAuthenticated(user: user));
      } else {
        emit(const AuthUnauthenticated());
      }
    } on ApiException catch (error) {
      if (!_isCurrentOperation(operationId)) return;

      emit(
        AuthSessionFailure(
          errorType: error.type,
        ),
      );
    } catch (_) {
      if (!_isCurrentOperation(operationId)) return;

      emit(
        const AuthSessionFailure(
          errorType: ApiErrorType.unknown,
        ),
      );
    }
  }

  // Login

  Future<void> login({
    required String username,
    required String password,
  }) async {
    if (isClosed ||
        _isLoggingOut ||
        state is AuthLoading ||
        state is AuthCheckingSession ||
        state is AuthAuthenticated) {
      return;
    }

    if (username.trim().isEmpty || password.isEmpty) {
      emit(
        const AuthFailure(
          errorType: ApiErrorType.validation,
        ),
      );
      return;
    }

    final operationId = ++_operationId;

    emit(const AuthLoading());

    try {
      final user = await authRepository.login(
        username: username.trim(),
        password: password,
      );

      if (!_isCurrentOperation(operationId)) return;

      emit(AuthAuthenticated(user: user));
    } on ApiException catch (error) {
      if (!_isCurrentOperation(operationId)) return;

      emit(
        AuthFailure(
          errorType: error.type,
        ),
      );
    } catch (_) {
      if (!_isCurrentOperation(operationId)) return;

      emit(
        const AuthFailure(
          errorType: ApiErrorType.unknown,
        ),
      );
    }
  }

  // Logout

  Future<void> logout() async {
    if (isClosed ||
        _isLoggingOut ||
        state is AuthLoading) {
      return;
    }

    _isLoggingOut = true;

    final operationId = ++_operationId;

    try {
      await authRepository.logout();

      if (!_isCurrentOperation(operationId)) return;

      emit(const AuthUnauthenticated());
    } catch (_) {
      if (!_isCurrentOperation(operationId)) return;

      emit(
        const AuthSessionFailure(
          errorType: ApiErrorType.unknown,
        ),
      );
    } finally {
      _isLoggingOut = false;
    }
  }

  // Handle expired session

  void sessionExpired() {
    if (isClosed || _isLoggingOut) return;

    _operationId++;

    emit(const AuthSessionExpired());
  }
}