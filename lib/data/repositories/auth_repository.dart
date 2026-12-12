import 'dart:convert';

import '../../core/constants/roles.dart';
import '../local/offline_database.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/secure_storage_service.dart';
import '../services/supabase_rpc_service.dart';

class AuthRepository {
  AuthRepository({
    required this._apiClient,
    required this._supabaseRpc,
    required this._storage,
    this._offlineDb,
    DateTime Function()? nowUtc,
  }) : _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  final ApiClient _apiClient;
  final SupabaseRpcService _supabaseRpc;
  final KeyValueStorage _storage;
  final OfflineDatabase? _offlineDb;
  final DateTime Function() _nowUtc;

  Future<({UserProfile user, DateTime sessionExpiresAt})> login({
    required String username,
    required String password,
  }) async {
    final decoded = await _apiClient.postJson(
      '/user/auth',
      authenticated: false,
      body: {
        'username': username.trim(),
        'password': password,
        'client': 'mobile',
      },
    );

    if (decoded is! Map<String, dynamic>) {
      throw ApiException('Authentication service returned an invalid response.');
    }

    final token = decoded['token']?.toString().trim() ?? '';
    final rawUser = decoded['user'];
    if (token.isEmpty || rawUser is! Map<String, dynamic>) {
      throw ApiException('Authentication service returned an invalid response.');
    }

    final user = UserProfile.fromJson(rawUser);
    if (user.id <= 0 || user.username.isEmpty || user.normalizedRole.isEmpty) {
      throw ApiException('Authentication service returned an invalid user.');
    }

    await _offlineDb?.clearEntityCaches();

    final createdAt = _nowUtc().toUtc();
    await _storage.write(ApiClient.tokenStorageKey, token);
    await _storage.write(ApiClient.userStorageKey, jsonEncode(user.toJson()));
    await _storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      createdAt.toIso8601String(),
    );

    return (
      user: user,
      sessionExpiresAt: _computeSessionExpiry(token, createdAt),
    );
  }

  Future<UserProfile> register({
    required String username,
    required String firstName,
    required String lastName,
    required String role,
    required String password,
  }) async {
    final cleanUsername = username.trim();
    final cleanFirst = firstName.trim();
    final cleanLast = lastName.trim();
    final cleanRole = normalizeRole(role);

    if (cleanUsername.isEmpty || cleanFirst.isEmpty || cleanRole.isEmpty) {
      throw ApiException('Please complete all required fields.');
    }
    if (password.length < 8) {
      throw ApiException('Password must be at least 8 characters.');
    }
    if (cleanRole == UserRole.admin) {
      throw ApiException('Admin accounts cannot be self-registered.');
    }

    return _supabaseRpc.registerMobileUser(
      username: cleanUsername,
      firstName: cleanFirst,
      lastName: cleanLast,
      role: cleanRole,
      password: password,
    );
  }

  Future<({UserProfile? user, bool expired, DateTime? sessionExpiresAt})>
      restoreSession() async {
    final token = await _storage.read(ApiClient.tokenStorageKey);
    final rawUser = await _storage.read(ApiClient.userStorageKey);
    final createdAtIso = await _storage.read(
      ApiClient.sessionCreatedAtStorageKey,
    );

    final hadStoredCredentials =
        (token != null && token.trim().isNotEmpty) ||
            (rawUser != null && rawUser.trim().isNotEmpty);

    if (!hadStoredCredentials) {
      return (user: null, expired: false, sessionExpiresAt: null);
    }

    if (ApiClient.isSessionExpired(
      token: token,
      createdAtIso: createdAtIso,
      nowUtc: _nowUtc(),
    )) {
      await _apiClient.clearSession();
      await _offlineDb?.clearEntityCaches();
      return (user: null, expired: true, sessionExpiresAt: null);
    }

    if (rawUser == null || rawUser.trim().isEmpty) {
      await _apiClient.clearSession();
      await _offlineDb?.clearEntityCaches();
      return (user: null, expired: true, sessionExpiresAt: null);
    }

    try {
      final decoded = jsonDecode(rawUser);
      if (decoded is! Map<String, dynamic>) {
        await _apiClient.clearSession();
        await _offlineDb?.clearEntityCaches();
        return (user: null, expired: false, sessionExpiresAt: null);
      }
      final user = UserProfile.fromJson(decoded);
      if (user.id <= 0 ||
          user.username.isEmpty ||
          user.normalizedRole.isEmpty) {
        await _apiClient.clearSession();
        await _offlineDb?.clearEntityCaches();
        return (user: null, expired: false, sessionExpiresAt: null);
      }
      final createdAt = DateTime.parse(createdAtIso!.trim()).toUtc();
      return (
        user: user,
        expired: false,
        sessionExpiresAt: _computeSessionExpiry(token!.trim(), createdAt),
      );
    } catch (_) {
      await _apiClient.clearSession();
      await _offlineDb?.clearEntityCaches();
      return (user: null, expired: false, sessionExpiresAt: null);
    }
  }

  Future<bool> isActiveSessionExpired() async {
    final token = await _storage.read(ApiClient.tokenStorageKey);
    final createdAtIso = await _storage.read(
      ApiClient.sessionCreatedAtStorageKey,
    );
    return ApiClient.isSessionExpired(
      token: token,
      createdAtIso: createdAtIso,
      nowUtc: _nowUtc(),
    );
  }

  /// Refreshes the user's live role and assigned `room_ids` from the backend
  /// so RBAC changes made by admins take effect without stale local privileges.
  Future<UserProfile?> refreshCurrentUser(UserProfile current) async {
    try {
      final decoded = await _apiClient.getJson('/user/${current.id}');
      if (decoded is! Map<String, dynamic>) return current;
      final refreshed = UserProfile.fromJson(decoded);
      if (refreshed.id <= 0 ||
          refreshed.username.isEmpty ||
          refreshed.normalizedRole.isEmpty) {
        return current;
      }
      await _storage.write(
        ApiClient.userStorageKey,
        jsonEncode(refreshed.toJson()),
      );
      return refreshed;
    } on ApiException catch (e) {
      if (e.statusCode == 401) return null;
      return current;
    } catch (_) {
      return current;
    }
  }

  Future<void> logout() async {
    try {
      final token = await _storage.read(ApiClient.tokenStorageKey);
      final createdAtIso = await _storage.read(
        ApiClient.sessionCreatedAtStorageKey,
      );
      if (!ApiClient.isSessionExpired(
        token: token,
        createdAtIso: createdAtIso,
        nowUtc: _nowUtc(),
      )) {
        await _apiClient
            .postJson('/user/logout', body: const {})
            .catchError((_) => null);
      }
    } finally {
      await _apiClient.clearSession();
      await _offlineDb?.clearEntityCaches();
    }
  }

  static DateTime _computeSessionExpiry(String token, DateTime createdAtUtc) {
    final clientLimit = createdAtUtc.add(ApiClient.sessionMaxAge);
    final jwtExp = ApiClient.parseJwtExpiryUtc(token);
    if (jwtExp != null && jwtExp.isBefore(clientLimit)) {
      return jwtExp;
    }
    return clientLimit;
  }
}
