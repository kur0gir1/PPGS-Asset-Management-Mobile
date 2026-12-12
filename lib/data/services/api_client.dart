import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../core/config/app_config.dart';
import 'secure_storage_service.dart';

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required this._config,
    required this._storage,
    http.Client? httpClient,
    DateTime Function()? nowUtc,
    this._onSessionCleared,
  })  : _httpClient = httpClient ?? http.Client(),
        _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  static const String tokenStorageKey = 'auth_token';
  static const String userStorageKey = 'auth_user';
  static const String sessionCreatedAtStorageKey = 'auth_session_created_at';
  static const Duration sessionMaxAge = Duration(days: 7);
  static const Duration _defaultTimeout = Duration(seconds: 12);
  static const Duration _authTimeout = Duration(seconds: 30);

  final AppConfig _config;
  final KeyValueStorage _storage;
  final http.Client _httpClient;
  final DateTime Function() _nowUtc;
  final Future<void> Function()? _onSessionCleared;

  final StreamController<void> _unauthorizedController =
      StreamController<void>.broadcast();

  Stream<void> get onUnauthorized => _unauthorizedController.stream;

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    var cleanPath = path.trim();
    if (!cleanPath.startsWith('/')) {
      cleanPath = '/$cleanPath';
    }
    if (cleanPath == '/api') {
      cleanPath = '/';
    } else if (cleanPath.startsWith('/api/')) {
      cleanPath = cleanPath.substring(4);
    }
    final uri = Uri.parse('${_config.apiBaseUrl}$cleanPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  Future<dynamic> getJson(
    String path, {
    bool authenticated = true,
    Map<String, String>? queryParameters,
  }) =>
      _sendJson(
        method: 'GET',
        path: path,
        authenticated: authenticated,
        queryParameters: queryParameters,
      );

  Future<dynamic> postJson(
    String path, {
    required Map<String, dynamic> body,
    bool authenticated = true,
  }) =>
      _sendJson(
        method: 'POST',
        path: path,
        body: body,
        authenticated: authenticated,
      );

  Future<dynamic> patchJson(
    String path, {
    required Map<String, dynamic> body,
    bool authenticated = true,
  }) =>
      _sendJson(
        method: 'PATCH',
        path: path,
        body: body,
        authenticated: authenticated,
      );

  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileFieldName,
    required Uint8List fileBytes,
    required String filename,
    required String contentType,
    bool authenticated = true,
  }) async {
    final token = await _resolveToken(authenticated);
    final uri = _buildUri(path);
    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(
        fileFieldName,
        fileBytes,
        filename: filename,
        contentType: MediaType.parse(contentType),
      ),
    );

    final timeout = _defaultTimeout;
    late final http.Response response;
    try {
      final streamed = await _httpClient.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(
        'The PPGS API request timed out after ${timeout.inSeconds} seconds (POST $path). Check your internet connection.',
        isNetworkError: true,
      );
    } catch (err) {
      throw ApiException(
        'Could not reach ${uri.host} from this device (POST $path): $err',
        isNetworkError: true,
      );
    }

    return _decodeAndValidateResponse(
      response: response,
      authenticated: authenticated,
    );
  }

  Future<dynamic> _sendJson({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    required bool authenticated,
  }) async {
    final token = await _resolveToken(authenticated);
    final uri = _buildUri(path, queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    final timeout = path == '/user/auth' ? _authTimeout : _defaultTimeout;
    late final http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await _httpClient.get(uri, headers: headers).timeout(timeout);
        case 'POST':
          response = await _httpClient
              .post(
                uri,
                headers: headers,
                body: body != null ? jsonEncode(body) : null,
              )
              .timeout(timeout);
        case 'PATCH':
          response = await _httpClient
              .patch(
                uri,
                headers: headers,
                body: body != null ? jsonEncode(body) : null,
              )
              .timeout(timeout);
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }
    } on TimeoutException {
      throw ApiException(
        'The PPGS API request timed out after ${timeout.inSeconds} seconds ($method $path). Check your internet connection.',
        isNetworkError: true,
      );
    } catch (err) {
      throw ApiException(
        'Could not reach ${uri.host} from this device ($method $path): $err',
        isNetworkError: true,
      );
    }

    return _decodeAndValidateResponse(
      response: response,
      authenticated: authenticated,
    );
  }

  /// Decodes numeric `exp` claim from a JWT token without requiring external packages.
  static DateTime? parseJwtExpiryUtc(String token) {
    final parts = token.trim().split('.');
    if (parts.length != 3) return null;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payloadJson = utf8.decode(base64Url.decode(normalized));
      final decoded = jsonDecode(payloadJson);
      if (decoded is Map<String, dynamic>) {
        final exp = decoded['exp'];
        if (exp is num) {
          return DateTime.fromMillisecondsSinceEpoch(
            (exp * 1000).round(),
            isUtc: true,
          );
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Checks both the 7-day client session age and JWT `exp` claim (if present).
  static bool isSessionExpired({
    required String? token,
    required String? createdAtIso,
    DateTime? nowUtc,
  }) {
    final cleanToken = token?.trim() ?? '';
    if (cleanToken.isEmpty || cleanToken.startsWith('supabase:')) {
      return true;
    }
    final cleanCreatedAt = createdAtIso?.trim() ?? '';
    if (cleanCreatedAt.isEmpty) {
      return true;
    }
    final createdAt = DateTime.tryParse(cleanCreatedAt)?.toUtc();
    if (createdAt == null) {
      return true;
    }
    final now = (nowUtc ?? DateTime.now()).toUtc();
    if (now.difference(createdAt) >= sessionMaxAge) {
      return true;
    }
    final jwtExp = parseJwtExpiryUtc(cleanToken);
    if (jwtExp != null && !now.isBefore(jwtExp)) {
      return true;
    }
    return false;
  }

  Future<String?> _resolveToken(bool authenticated) async {
    if (!authenticated) return null;
    final token = await _storage.read(tokenStorageKey);
    final createdAtIso = await _storage.read(sessionCreatedAtStorageKey);
    if (isSessionExpired(
      token: token,
      createdAtIso: createdAtIso,
      nowUtc: _nowUtc(),
    )) {
      await clearSession();
      _unauthorizedController.add(null);
      throw ApiException(
        'Your 7-day session has expired. Please sign in again.',
        statusCode: 401,
      );
    }
    return token!.trim();
  }

  dynamic _decodeAndValidateResponse({
    required http.Response response,
    required bool authenticated,
  }) {
    dynamic decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = response.body;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMsg = decoded is Map && decoded['message'] is String
          ? (decoded['message'] as String).trim()
          : null;

      final isInvalidToken403 = response.statusCode == 403 &&
          (serverMsg ?? '').toLowerCase().contains('invalid token');

      if ((response.statusCode == 401 || isInvalidToken403) && authenticated) {
        unawaited(clearSession());
        _unauthorizedController.add(null);
        throw ApiException(
          'Your session has expired. Please sign in again.',
          statusCode: 401,
        );
      }

      throw ApiException(
        serverMsg?.isNotEmpty == true
            ? serverMsg!
            : 'The PPGS API request failed (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (decoded == null || decoded is String) {
      throw ApiException('The PPGS API returned an invalid response.');
    }
    return decoded;
  }

  Future<void> clearSession() async {
    await _storage.delete(tokenStorageKey);
    await _storage.delete(userStorageKey);
    await _storage.delete(sessionCreatedAtStorageKey);
    if (_onSessionCleared != null) {
      try {
        await _onSessionCleared();
      } catch (_) {}
    }
  }

  void dispose() {
    _unauthorizedController.close();
  }
}
