import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthTokens {
  final String accessToken;
  final String refreshToken;

  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
  });
}

class StoredSession {
  final int generation;
  final int revision;
  final AuthTokens tokens;

  const StoredSession({
    required this.generation,
    required this.revision,
    required this.tokens,
  });
}

class TokenStorage {
  final FlutterSecureStorage _storage;

  static const String _sessionKey = 'auth_session';

  int _generation = 0;
  int _revision = 0;

  Future<void> _pending = Future<void>.value();

  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());

    _pending = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );

    return result;
  }

  Future<void> _writeTokens(AuthTokens tokens) async {
    if (tokens.accessToken.isEmpty ||
        tokens.refreshToken.isEmpty) {
      throw ArgumentError('Invalid authentication tokens');
    }

    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({
        'accessToken': tokens.accessToken,
        'refreshToken': tokens.refreshToken,
      }),
    );
  }

  Future<void> saveTokens(AuthTokens tokens) {
    return _locked(() async {
      await _writeTokens(tokens);
      _generation++;
      _revision = 0;
    });
  }

  Future<StoredSession?> readSession() {
    return _locked(() async {
      final value = await _storage.read(key: _sessionKey);

      if (value == null) return null;

      final data = jsonDecode(value);

      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid stored session');
      }

      final accessToken = data['accessToken'];
      final refreshToken = data['refreshToken'];

      if (accessToken is! String ||
          refreshToken is! String ||
          accessToken.isEmpty ||
          refreshToken.isEmpty) {
        throw const FormatException('Invalid stored session');
      }

      return StoredSession(
        generation: _generation,
        revision: _revision,
        tokens: AuthTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        ),
      );
    });
  }

  Future<AuthTokens?> readTokens() async {
    return (await readSession())?.tokens;
  }

  Future<bool> updateTokens(
    StoredSession session,
    AuthTokens tokens,
  ) {
    return _locked(() async {
      if (session.generation != _generation ||
          session.revision != _revision) {
        return false;
      }

      await _writeTokens(tokens);
      _revision++;

      return true;
    });
  }

  Future<void> _clear() async {
    await _storage.delete(key: _sessionKey);
    _generation++;
    _revision = 0;
  }

  Future<void> clearTokens() {
    return _locked(_clear);
  }

  Future<bool> clearIfCurrent(StoredSession session) {
    return _locked(() async {
      if (session.generation != _generation ||
          session.revision != _revision) {
        return false;
      }

      await _clear();
      return true;
    });
  }
}