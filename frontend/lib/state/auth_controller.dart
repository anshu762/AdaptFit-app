import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api_client.dart';
import '../core/models.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// Owns the session: token (kept in secure storage), current user and sign-in state.
class AuthController extends ChangeNotifier {
  AuthController(this.api, {FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage() {
    api.onUnauthorized = _forceSignOut;
  }

  final ApiClient api;
  final FlutterSecureStorage _storage;
  static const _tokenKey = 'adaptfit_token';

  AuthStatus status = AuthStatus.unknown;
  AppUser? user;
  String? restoreError;

  /// Called once at start-up. Distinguishes "signed out" from "server unreachable".
  Future<void> restore() async {
    restoreError = null;
    status = AuthStatus.unknown;
    notifyListeners();
    String? token;
    try {
      token = await _storage.read(key: _tokenKey);
    } catch (_) {
      token = null;
    }
    if (token == null || token.isEmpty) {
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    api.token = token;
    try {
      final res = await api.get('/me');
      user = AppUser.fromJson(Map<String, dynamic>.from(res['user'] as Map));
      status = AuthStatus.signedIn;
    } on ApiException catch (e) {
      if (e.isNetwork) {
        restoreError = e.message;
      } else {
        await _clear();
      }
    }
    notifyListeners();
  }

  Future<void> _persist(String token) async {
    api.token = token;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {
      // Session still works in memory if secure storage is unavailable.
    }
  }

  Future<void> _clear() async {
    api.token = null;
    user = null;
    status = AuthStatus.signedOut;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  void _forceSignOut() {
    if (status == AuthStatus.signedOut) return;
    _clear().then((_) => notifyListeners());
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('/auth/login', {'email': email.trim(), 'password': password});
    await _persist(res['token'] as String);
    user = AppUser.fromJson(Map<String, dynamic>.from(res['user'] as Map));
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> register({
    required String email,
    required String password,
    required String role,
  }) async {
    final isAthlete = role == 'athlete';
    final res = await api.post('/auth/register', {
      'email': email.trim(),
      'password': password,
      'role': role,
      'consents': {
        'disclaimer': true,
        if (isAthlete) 'medical_clearance': true,
        if (isAthlete) 'health_data': true,
      },
    });
    await _persist(res['token'] as String);
    user = AppUser.fromJson(Map<String, dynamic>.from(res['user'] as Map));
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  /// Returns the development reset code when the server exposes one (never in production).
  Future<String?> forgotPassword(String email) async {
    final res = await api.post('/auth/forgot', {'email': email.trim()});
    return res is Map ? res['dev_reset_token']?.toString() : null;
  }

  Future<void> resetPassword(String email, String token, String password) async {
    await api.post('/auth/reset', {'email': email.trim(), 'token': token.trim(), 'password': password});
  }

  Future<void> logout() async {
    await _clear();
    notifyListeners();
  }

  Future<void> deleteAccount(String password) async {
    await api.delete('/me', body: {'password': password});
    await _clear();
    notifyListeners();
  }

  void markOnboarded() {
    user?.onboardingDone = true;
    notifyListeners();
  }
}
