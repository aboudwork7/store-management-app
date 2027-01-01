import 'package:equatable/equatable.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/auth/data/models/auth_user_model.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

// Initial state

final class AuthInitial extends AuthState {
  const AuthInitial();
}

// Checking stored session

final class AuthCheckingSession extends AuthState {
  const AuthCheckingSession();
}

// Login in progress

final class AuthLoading extends AuthState {
  const AuthLoading();
}

// Successfully authenticated

final class AuthAuthenticated extends AuthState {
  final AuthUserModel user;

  const AuthAuthenticated({
    required this.user,
  });

  @override
  List<Object?> get props => [user];
}

// No active session

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

// Login failure

final class AuthFailure extends AuthState {
  final ApiErrorType errorType;

  const AuthFailure({
    required this.errorType,
  });

  @override
  List<Object?> get props => [errorType];
}

// Session restoration failure

final class AuthSessionFailure extends AuthState {
  final ApiErrorType errorType;

  const AuthSessionFailure({
    required this.errorType,
  });

  @override
  List<Object?> get props => [errorType];
}

// Session expired

final class AuthSessionExpired extends AuthState {
  const AuthSessionExpired();
}