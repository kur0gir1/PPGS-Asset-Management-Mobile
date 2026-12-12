import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/constants/roles.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/services/api_client.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._authRepository,
    required this._apiClient,
  }) {
    _unauthorizedSub = _apiClient.onUnauthorized.listen((_) {
      if (_user != null) {
        _user = null;
        _sessionExpiresAt = null;
        _sessionExpiredNotice = true;
        _sessionExpiredMessage =
            'Your session has expired. Please sign in again.';
        notifyListeners();
      }
    });
  }

  final AuthRepository _authRepository;
  final ApiClient _apiClient;
  late final StreamSubscription<void> _unauthorizedSub;

  UserProfile? _user;
  UserProfile? get user => _user;

  DateTime? _sessionExpiresAt;
  DateTime? get sessionExpiresAt => _sessionExpiresAt;

  bool get isAuthenticated => _user != null;

  bool _isBootstrapping = true;
  bool get isBootstrapping => _isBootstrapping;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  String? _error;
  String? get error => _error;

  bool _sessionExpiredNotice = false;
  String? _sessionExpiredMessage;

  String? consumeSessionExpiredNoticeMessage() {
    if (!_sessionExpiredNotice) return null;
    _sessionExpiredNotice = false;
    final msg = _sessionExpiredMessage ??
        'Your 7-day session has expired. Please sign in again.';
    _sessionExpiredMessage = null;
    return msg;
  }

  bool consumeSessionExpiredNotice() =>
      consumeSessionExpiredNoticeMessage() != null;

  Future<void> bootstrap() async {
    _isBootstrapping = true;
    notifyListeners();
    try {
      final restored = await _authRepository.restoreSession();
      _user = restored.user;
      _sessionExpiresAt = restored.sessionExpiresAt;
      if (restored.expired) {
        _sessionExpiredNotice = true;
        _sessionExpiredMessage =
            'Your 7-day session expired. Please sign in again.';
      }
    } finally {
      _isBootstrapping = false;
      notifyListeners();
    }

    if (_user != null) {
      unawaited(refreshUserPermissions());
    }
  }

  Future<void> refreshUserPermissions() async {
    final current = _user;
    if (current == null) return;
    final refreshed = await _authRepository.refreshCurrentUser(current);
    if (refreshed == null) {
      if (_user != null) {
        _user = null;
        _sessionExpiresAt = null;
        _sessionExpiredNotice = true;
        _sessionExpiredMessage =
            'Your session has expired. Please sign in again.';
        notifyListeners();
      }
      return;
    }
    if (_user != null && _profileScopeChanged(_user!, refreshed)) {
      _user = refreshed;
      notifyListeners();
    }
  }

  Future<bool> verifySessionValidity() async {
    if (_user == null) return false;
    final expired = await _authRepository.isActiveSessionExpired();
    if (!expired) return true;
    await _authRepository.logout();
    _user = null;
    _sessionExpiresAt = null;
    _sessionExpiredNotice = true;
    _sessionExpiredMessage =
        'Your 7-day session has expired. Please sign in again.';
    notifyListeners();
    return false;
  }

  static bool _profileScopeChanged(UserProfile a, UserProfile b) {
    if (a.normalizedRole != b.normalizedRole) return true;
    if (a.roomIds.length != b.roomIds.length) return true;
    for (var i = 0; i < a.roomIds.length; i++) {
      if (a.roomIds[i] != b.roomIds[i]) return true;
    }
    return a.displayName != b.displayName;
  }

  Future<({bool success, String? error})> login({
    required String username,
    required String password,
  }) async {
    _isSubmitting = true;
    _error = null;
    notifyListeners();

    try {
      final res = await _authRepository.login(
        username: username,
        password: password,
      );
      _user = res.user;
      _sessionExpiresAt = res.sessionExpiresAt;
      _sessionExpiredNotice = false;
      _sessionExpiredMessage = null;
      return (success: true, error: null);
    } catch (err) {
      final message = err.toString();
      _error = message;
      return (success: false, error: message);
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<({bool success, String? error})> register({
    required String username,
    required String firstName,
    required String lastName,
    required String role,
    required String password,
  }) async {
    _isSubmitting = true;
    _error = null;
    notifyListeners();

    try {
      await _authRepository.register(
        username: username,
        firstName: firstName,
        lastName: lastName,
        role: role,
        password: password,
      );
      return (success: true, error: null);
    } catch (err) {
      final message = err.toString();
      _error = message;
      return (success: false, error: message);
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _authRepository.logout();
    _user = null;
    _sessionExpiresAt = null;
    _error = null;
    notifyListeners();
  }

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  String get defaultHomeRoute =>
      isTeacherRole(_user?.role) ? '/repair' : '/home';

  @override
  void dispose() {
    _unauthorizedSub.cancel();
    super.dispose();
  }
}
