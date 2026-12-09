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
  });

  final ApiClient _apiClient;
  final SupabaseRpcService _supabaseRpc;
  final KeyValueStorage _storage;
  final OfflineDatabase? _offlineDb;

  Future<UserProfile> login({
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
    if (user.id <= 0 || user.username.isEmpty) {
      throw ApiException('Authentication service returned an invalid user.');
    }

    await _storage.write(ApiClient.tokenStorageKey, token);
    await _storage.write(ApiClient.userStorageKey, jsonEncode(user.toJson()));
    return user;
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

  Future<UserProfile?> restoreSession() async {
    final token = await _storage.read(ApiClient.tokenStorageKey);
    final rawUser = await _storage.read(ApiClient.userStorageKey);
    if (token == null ||
        token.trim().isEmpty ||
        token.startsWith('supabase:') ||
        rawUser == null ||
        rawUser.trim().isEmpty) {
      await _apiClient.clearSession();
      return null;
    }

    try {
      final decoded = jsonDecode(rawUser);
      if (decoded is! Map<String, dynamic>) {
        await _apiClient.clearSession();
        return null;
      }
      final user = UserProfile.fromJson(decoded);
      if (user.id <= 0 || user.username.isEmpty) {
        await _apiClient.clearSession();
        return null;
      }
      return user;
    } catch (_) {
      await _apiClient.clearSession();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      final token = await _storage.read(ApiClient.tokenStorageKey);
      if (token != null && token.trim().isNotEmpty) {
        await _apiClient
            .postJson('/user/logout', body: const {})
            .catchError((_) => null);
      }
    } finally {
      await _apiClient.clearSession();
      await _offlineDb?.clearEntityCaches();
    }
  }
}
