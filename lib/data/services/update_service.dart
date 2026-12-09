import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.tagName,
    required this.releaseNotes,
    required this.htmlUrl,
    this.apkDownloadUrl,
    this.apkName,
    this.apkSizeBytes,
    this.sha256Url,
  });

  final String version;
  final String tagName;
  final String releaseNotes;
  final String htmlUrl;
  final String? apkDownloadUrl;
  final String? apkName;
  final int? apkSizeBytes;
  final String? sha256Url;
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

class UpdateService extends ChangeNotifier {
  UpdateService({
    required this._config,
    http.Client? httpClient,
    Future<String> Function()? getCurrentVersion,
    Future<void> Function(String apkPath)? openApkFile,
    Future<bool> Function(Uri uri)? launchExternalUrl,
    Future<Directory> Function()? getTempDirectory,
    this._isAndroidPlatform,
  })  : _httpClient = httpClient ?? http.Client(),
        _getCurrentVersion = getCurrentVersion ?? _defaultCurrentVersion,
        _openApkFile = openApkFile ?? _defaultOpenApkFile,
        _launchExternalUrl = launchExternalUrl ?? _defaultLaunchExternalUrl,
        _getTempDirectory = getTempDirectory ?? getTemporaryDirectory;

  final AppConfig _config;
  final http.Client _httpClient;
  final Future<String> Function() _getCurrentVersion;
  final Future<void> Function(String apkPath) _openApkFile;
  final Future<bool> Function(Uri uri) _launchExternalUrl;
  final Future<Directory> Function() _getTempDirectory;
  final bool? _isAndroidPlatform;

  UpdateInfo? _availableUpdate;
  UpdateInfo? get availableUpdate => _availableUpdate;

  String _currentVersion = '';
  String get currentVersion => _currentVersion;

  bool _isChecking = false;
  bool get isChecking => _isChecking;

  bool _isDownloading = false;
  bool get isDownloading => _isDownloading;

  double? _downloadProgress;
  double? get downloadProgress => _downloadProgress;

  bool _dismissedForSession = false;
  String? _error;
  String? get error => _error;

  bool get hasVisibleUpdate => _availableUpdate != null && !_dismissedForSession;

  static Future<String> _defaultCurrentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  static Future<void> _defaultOpenApkFile(String apkPath) async {
    final result = await OpenFilex.open(
      apkPath,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw StateError(result.message);
    }
  }

  static Future<bool> _defaultLaunchExternalUrl(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static String normalizeVersion(String raw) {
    return raw
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('-')
        .first
        .trim();
  }

  /// Compares semantic versions like `v1.10.0` vs `1.2.0`.
  static bool isNewerVersion(String latestTag, String currentVersion) {
    final latestParts = _parseParts(latestTag);
    final currentParts = _parseParts(currentVersion);
    if (latestParts.isEmpty || currentParts.isEmpty) return false;

    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;
    for (var i = 0; i < maxLen; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }

  static List<int> _parseParts(String raw) {
    final cleaned = normalizeVersion(raw);
    if (cleaned.isEmpty) return const [];
    final segments = cleaned.split('.');
    final parsed = <int>[];
    for (final seg in segments) {
      final value = int.tryParse(seg);
      if (value == null) return const [];
      parsed.add(value);
    }
    return parsed;
  }

  /// Parses SHA-256 hex digest for [filename] from `SHA256SUMS.txt`.
  static String? parseExpectedSha256(String checksumsText, String filename) {
    final cleanTarget = p.basename(filename).trim().toLowerCase();
    for (final line in LineSplitter.split(checksumsText)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final match =
          RegExp(r'^([a-fA-F0-9]{64})\s+[*]?(.+)$').firstMatch(trimmed);
      if (match == null) continue;
      final digest = match.group(1)!.toLowerCase();
      final filePart = p.basename(match.group(2)!.trim()).toLowerCase();
      if (filePart == cleanTarget) {
        return digest;
      }
    }
    return null;
  }

  Future<UpdateInfo?> checkForUpdates({bool silent = true}) async {
    if (_isChecking) return _availableUpdate;
    _isChecking = true;
    _error = null;
    if (!silent) {
      _dismissedForSession = false;
    }
    notifyListeners();

    try {
      _currentVersion = await _getCurrentVersion();
      final repo = _config.githubRepo.trim();
      if (repo.isEmpty || !repo.contains('/')) {
        if (!silent) {
          _error = 'GitHub repository is not configured (GITHUB_REPO).';
        }
        return null;
      }

      final uri = Uri.parse(
        'https://api.github.com/repos/$repo/releases/latest',
      );
      final response = await _httpClient.get(
        uri,
        headers: const {
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 404) {
        _availableUpdate = null;
        return null;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Update check failed (${response.statusCode}).');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw StateError('Invalid update manifest response.');
      }

      if (decoded['draft'] == true || decoded['prerelease'] == true) {
        _availableUpdate = null;
        return null;
      }

      final tagName = (decoded['tag_name'] ?? '').toString().trim();
      if (tagName.isEmpty || !isNewerVersion(tagName, _currentVersion)) {
        _availableUpdate = null;
        return null;
      }

      String? apkUrl;
      String? apkName;
      int? apkSize;
      String? shaUrl;

      final assets = decoded['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is! Map<String, dynamic>) continue;
          final name = (item['name'] ?? '').toString().trim();
          final lower = name.toLowerCase();
          final downloadUrl =
              (item['browser_download_url'] ?? '').toString().trim();
          if (downloadUrl.isEmpty) continue;

          if (apkUrl == null && lower.endsWith('.apk')) {
            apkUrl = downloadUrl;
            apkName = name;
            apkSize = (item['size'] as num?)?.toInt();
          } else if (shaUrl == null && lower == 'sha256sums.txt') {
            shaUrl = downloadUrl;
          }
        }
      }

      final update = UpdateInfo(
        version: normalizeVersion(tagName),
        tagName: tagName,
        releaseNotes: (decoded['body'] ?? '').toString().trim(),
        htmlUrl: (decoded['html_url'] ??
                'https://github.com/$repo/releases/latest')
            .toString()
            .trim(),
        apkDownloadUrl: apkUrl,
        apkName: apkName,
        apkSizeBytes: apkSize,
        sha256Url: shaUrl,
      );

      _availableUpdate = update;
      return update;
    } catch (err) {
      if (!silent) {
        _error = err.toString();
      }
      return null;
    } finally {
      _isChecking = false;
      notifyListeners();
    }
  }

  void dismissForSession() {
    _dismissedForSession = true;
    notifyListeners();
  }

  Future<({bool started, String? error})> downloadAndInstallUpdate() async {
    final update = _availableUpdate;
    if (update == null || _isDownloading) {
      return (started: false, error: null);
    }

    _error = null;
    final isAndroid = _isAndroidPlatform ?? (!kIsWeb && Platform.isAndroid);
    if (!isAndroid || update.apkDownloadUrl == null) {
      final launched = await _launchExternalUrl(Uri.parse(update.htmlUrl));
      return (
        started: launched,
        error: launched ? null : 'Could not open release page.',
      );
    }

    _isDownloading = true;
    _downloadProgress = 0;
    notifyListeners();

    File? downloadedFile;
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(update.apkDownloadUrl!));
      final streamed =
          await _httpClient.send(request).timeout(const Duration(minutes: 2));
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw StateError(
          'Failed to download APK (${streamed.statusCode}).',
        );
      }

      final totalBytes = streamed.contentLength ?? update.apkSizeBytes ?? 0;
      final tempDir = await _getTempDirectory();
      final filename = update.apkName?.isNotEmpty == true
          ? update.apkName!
          : 'ppgs-asset-mobile-${update.tagName}.apk';
      final file = File(p.join(tempDir.path, filename));
      downloadedFile = file;
      sink = file.openWrite();
      final digestSink = _DigestSink();
      final hashInput = sha256.startChunkedConversion(digestSink);
      var received = 0;

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        hashInput.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          _downloadProgress = (received / totalBytes).clamp(0.0, 1.0);
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      hashInput.close();

      if (update.sha256Url != null) {
        final shaResponse = await _httpClient
            .get(Uri.parse(update.sha256Url!))
            .timeout(const Duration(seconds: 15));
        if (shaResponse.statusCode >= 200 && shaResponse.statusCode < 300) {
          final expected = parseExpectedSha256(shaResponse.body, filename);
          if (expected != null) {
            final actual =
                (digestSink.value?.toString() ?? '').toLowerCase();
            if (actual != expected) {
              if (await file.exists()) {
                await file.delete();
              }
              throw StateError(
                'Downloaded APK failed SHA-256 integrity verification.',
              );
            }
          }
        }
      }

      _downloadProgress = 1.0;
      notifyListeners();

      await _openApkFile(file.path);
      return (started: true, error: null);
    } catch (err) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (downloadedFile != null && await downloadedFile.exists()) {
        try {
          await downloadedFile.delete();
        } catch (_) {}
      }
      _error = err.toString();
      return (started: false, error: _error);
    } finally {
      _isDownloading = false;
      notifyListeners();
    }
  }

  Future<bool> openReleasePage() async {
    final update = _availableUpdate;
    if (update == null) return false;
    return _launchExternalUrl(Uri.parse(update.htmlUrl));
  }
}
