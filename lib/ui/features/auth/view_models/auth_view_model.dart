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
        _sessionExpiredNotice = true;
        notifyListeners();
      }
    });
  }

  final AuthRepository _authRepository;
  final ApiClient _apiClient;
  late final StreamSubscription<void> _unauthorizedSub;

  UserProfile? _user;
  UserProfile? get user => _user;

  bool get isAuthenticated => _user != null;

  bool _isBootstrapping = true;
  bool get isBootstrapping => _isBootstrapping;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  String? _error;
  String? get error => _error;

  bool _sessionExpiredNotice = false;
  bool consumeSessionExpiredNotice() {
    final flag = _sessionExpiredNotice;
    _sessionExpiredNotice = false;
    return flag;
  }

  Future<void> bootstrap() async {
    _isBootstrapping = true;
    notifyListeners();
    try {
      _user = await _authRepository.restoreSession();
    } finally {
      _isBootstrapping = false;
      notifyListeners();
    }
  }

  Future<({bool success, String? error})> login({
    required String username,
    required String password,
  }) async {
    _isSubmitting = true;
    _error = null;
    notifyListeners();

    try {
      final loggedIn = await _authRepository.login(
        username: username,
        password: password,
      );
      _user = loggedIn;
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
