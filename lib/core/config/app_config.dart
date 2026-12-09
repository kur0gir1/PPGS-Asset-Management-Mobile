import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Runtime configuration resolved from `--dart-define` / `--dart-define-from-file`
/// first, then from `.env` loaded via `flutter_dotenv`. Zero hardcoded secrets.
class AppConfig {
  const AppConfig({
    required this.apiOrigin,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    this.githubRepo = '',
  });

  factory AppConfig.fromEnvironment() {
    const defineApi = String.fromEnvironment('API_BASE_URL');
    const defineSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const defineSupabaseKey =
        String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    const defineGithubRepo = String.fromEnvironment('GITHUB_REPO');

    final envApi = _resolve(defineApi, 'API_BASE_URL');
    final envSupabaseUrl = _resolve(defineSupabaseUrl, 'SUPABASE_URL');
    final envSupabaseKey =
        _resolve(defineSupabaseKey, 'SUPABASE_PUBLISHABLE_KEY');
    final envGithubRepo = _resolve(defineGithubRepo, 'GITHUB_REPO');

    if (envApi.isEmpty) {
      throw StateError(
        'Missing API_BASE_URL. Provide it in .env or via --dart-define=API_BASE_URL=...',
      );
    }
    if (envSupabaseUrl.isEmpty) {
      throw StateError(
        'Missing SUPABASE_URL. Provide it in .env or via --dart-define=SUPABASE_URL=...',
      );
    }
    if (envSupabaseKey.isEmpty) {
      throw StateError(
        'Missing SUPABASE_PUBLISHABLE_KEY. Provide it in .env or via --dart-define=SUPABASE_PUBLISHABLE_KEY=...',
      );
    }

    return AppConfig(
      apiOrigin: envApi,
      supabaseUrl: envSupabaseUrl,
      supabasePublishableKey: envSupabaseKey,
      githubRepo: envGithubRepo,
    );
  }

  static String _resolve(String compileTimeValue, String key) {
    final trimmedCompile = compileTimeValue.trim();
    if (trimmedCompile.isNotEmpty) return trimmedCompile;
    if (dotenv.isInitialized) {
      return (dotenv.env[key] ?? '').trim();
    }
    return '';
  }

  final String apiOrigin;
  final String supabaseUrl;
  final String supabasePublishableKey;
  final String githubRepo;

  /// Normalized Express API base URL ending in `/api` without `/api/api`.
  String get apiBaseUrl {
    final trimmed = apiOrigin.trim();
    final uri = Uri.parse(trimmed);
    if (!uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw StateError('API_BASE_URL must use HTTP or HTTPS.');
    }
    final origin = uri.hasPort
        ? '${uri.scheme}://${uri.host}:${uri.port}'
        : '${uri.scheme}://${uri.host}';
    return '$origin/api';
  }

  /// Normalized Supabase REST RPC URL base without trailing slash.
  String get normalizedSupabaseUrl {
    return supabaseUrl
        .trim()
        .replaceAll(RegExp(r'/rest/v1/?$', caseSensitive: false), '')
        .replaceAll(RegExp(r'/+$'), '');
  }
}
