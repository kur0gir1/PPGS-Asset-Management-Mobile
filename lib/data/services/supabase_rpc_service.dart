import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import '../../core/constants/roles.dart';
import '../models/user_profile.dart';
import 'api_client.dart';

class SupabaseRpcService {
  SupabaseRpcService({
    required this._config,
    http.Client? httpClient,
  })  : _httpClient = httpClient ?? http.Client();

  final AppConfig _config;
  final http.Client _httpClient;

  /// Calls Supabase PostgREST `mobile_register` RPC using only the publishable key.
  Future<UserProfile> registerMobileUser({
    required String username,
    required String firstName,
    required String lastName,
    required String role,
    required String password,
  }) async {
    final normalizedRole = normalizeRole(role);
    if (normalizedRole == UserRole.admin) {
      throw ApiException('Admin accounts cannot be self-registered.');
    }

    final uri = Uri.parse(
      '${_config.normalizedSupabaseUrl}/rest/v1/rpc/mobile_register',
    );

    late final http.Response response;
    try {
      response = await _httpClient
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'apikey': _config.supabasePublishableKey,
              'Authorization': 'Bearer ${_config.supabasePublishableKey}',
            },
            body: jsonEncode({
              'p_username': username.trim(),
              'p_first_name': firstName.trim(),
              'p_last_name': lastName.trim(),
              'p_role': role.trim(),
              'p_password': password,
            }),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('Registration timed out. Check your internet connection.');
    } catch (err) {
      throw ApiException('Registration failed: $err');
    }

    dynamic decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = response.body;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final rawMessage = decoded is Map
          ? (decoded['message'] ?? decoded['error_description'] ?? '').toString()
          : decoded?.toString() ?? '';
      if (RegExp(r'duplicate|already exists|unique', caseSensitive: false)
          .hasMatch(rawMessage)) {
        throw ApiException('That username is already in use.');
      }
      throw ApiException(
        rawMessage.isNotEmpty
            ? 'Registration service error: $rawMessage'
            : 'Registration failed (${response.statusCode}).',
      );
    }

    final record = decoded is List && decoded.isNotEmpty
        ? decoded.first
        : decoded;

    if (record is! Map<String, dynamic>) {
      throw ApiException('Authentication service returned an invalid response.');
    }

    final user = UserProfile.fromJson({
      ...record,
      'role': role.trim(),
    });
    if (user.id <= 0 || user.username.isEmpty) {
      throw ApiException('Authentication service returned an invalid user.');
    }
    return user;
  }
}
