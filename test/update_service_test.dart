import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ppgs_asset_management_mobile/core/config/app_config.dart';
import 'package:ppgs_asset_management_mobile/data/services/update_service.dart';

void main() {
  const testConfig = AppConfig(
    apiOrigin: 'https://ppgs-assetory.vercel.app',
    supabaseUrl: 'https://example.supabase.co',
    supabasePublishableKey: 'sb_publishable_test',
    githubRepo: 'kur0gir1/PPGS-Asset-Management-Mobile',
  );

  test('isNewerVersion handles semver tags, prefixes, and multi-digit segments',
      () {
    expect(UpdateService.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
    expect(UpdateService.isNewerVersion('v1.10.0', '1.2.0'), isTrue);
    expect(UpdateService.isNewerVersion('v2.0.0+12', '1.9.9'), isTrue);
    expect(UpdateService.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
    expect(UpdateService.isNewerVersion('v0.9.9', '1.0.0'), isFalse);
    expect(UpdateService.isNewerVersion('invalid', '1.0.0'), isFalse);
  });

  test('parseExpectedSha256 extracts matching digest from SHA256SUMS.txt', () {
    const sums = '''
0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  ppgs-asset-mobile-v1.0.1.apk
fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210  ppgs-asset-mobile-v1.0.1.aab
''';
    expect(
      UpdateService.parseExpectedSha256(sums, 'ppgs-asset-mobile-v1.0.1.apk'),
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );
    expect(
      UpdateService.parseExpectedSha256(sums, 'other.apk'),
      isNull,
    );
  });

  test('checkForUpdates detects newer GitHub release with APK and SHA256SUMS',
      () async {
    final client = MockClient((request) async {
      expect(
        request.url.toString(),
        'https://api.github.com/repos/kur0gir1/PPGS-Asset-Management-Mobile/releases/latest',
      );
      return http.Response(
        jsonEncode({
          'tag_name': 'v1.2.0',
          'body': 'Added offline SQLite sync and in-app updates.',
          'html_url':
              'https://github.com/kur0gir1/PPGS-Asset-Management-Mobile/releases/tag/v1.2.0',
          'draft': false,
          'prerelease': false,
          'assets': [
            {
              'name': 'ppgs-asset-mobile-v1.2.0.apk',
              'size': 24000000,
              'browser_download_url':
                  'https://github.com/kur0gir1/PPGS-Asset-Management-Mobile/releases/download/v1.2.0/ppgs-asset-mobile-v1.2.0.apk',
            },
            {
              'name': 'SHA256SUMS.txt',
              'size': 256,
              'browser_download_url':
                  'https://github.com/kur0gir1/PPGS-Asset-Management-Mobile/releases/download/v1.2.0/SHA256SUMS.txt',
            },
          ],
        }),
        200,
      );
    });

    final service = UpdateService(
      config: testConfig,
      httpClient: client,
      getCurrentVersion: () async => '1.0.0',
    );

    final update = await service.checkForUpdates(silent: true);
    expect(update, isNotNull);
    expect(update!.version, '1.2.0');
    expect(update.apkName, 'ppgs-asset-mobile-v1.2.0.apk');
    expect(update.sha256Url, endsWith('SHA256SUMS.txt'));
    expect(service.hasVisibleUpdate, isTrue);

    service.dismissForSession();
    expect(service.hasVisibleUpdate, isFalse);
  });

  test('checkForUpdates returns null silently when offline and silent=true',
      () async {
    final client = MockClient((_) async => throw Exception('No network'));
    final service = UpdateService(
      config: testConfig,
      httpClient: client,
      getCurrentVersion: () async => '1.0.0',
    );

    final update = await service.checkForUpdates(silent: true);
    expect(update, isNull);
    expect(service.error, isNull);
  });

  test('downloadAndInstallUpdate verifies streaming SHA-256 and opens APK',
      () async {
    final chunk1 = utf8.encode('PK\x03\x04ppgs-chunk-one-');
    final chunk2 = utf8.encode('ppgs-chunk-two');
    final allBytes = <int>[...chunk1, ...chunk2];
    final expectedDigest = sha256.convert(allBytes).toString();
    final tempDir = await Directory.systemTemp.createTemp('ppgs_update_ok_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final client = MockClient.streaming((request, _) async {
      final path = request.url.path;
      if (path.endsWith('/releases/latest')) {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({
                'tag_name': 'v1.2.0',
                'body': 'Streaming SHA-256 test',
                'html_url': 'https://example.com/v1.2.0',
                'assets': [
                  {
                    'name': 'ppgs-asset-mobile-v1.2.0.apk',
                    'size': allBytes.length,
                    'browser_download_url':
                        'https://example.com/ppgs-asset-mobile-v1.2.0.apk',
                  },
                  {
                    'name': 'SHA256SUMS.txt',
                    'size': 100,
                    'browser_download_url': 'https://example.com/SHA256SUMS.txt',
                  },
                ],
              }),
            ),
          ),
          200,
        );
      }
      if (path.endsWith('.apk')) {
        return http.StreamedResponse(
          Stream.fromIterable([chunk1, chunk2]),
          200,
          contentLength: allBytes.length,
        );
      }
      if (path.endsWith('SHA256SUMS.txt')) {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode('$expectedDigest  ppgs-asset-mobile-v1.2.0.apk\n'),
          ),
          200,
        );
      }
      return http.StreamedResponse(const Stream.empty(), 404);
    });

    String? openedPath;
    final service = UpdateService(
      config: testConfig,
      httpClient: client,
      getCurrentVersion: () async => '1.0.0',
      getTempDirectory: () async => tempDir,
      isAndroidPlatform: true,
      openApkFile: (apkPath) async {
        openedPath = apkPath;
      },
    );

    final available = await service.checkForUpdates(silent: false);
    expect(available, isNotNull);

    final result = await service.downloadAndInstallUpdate();
    expect(result.started, isTrue);
    expect(result.error, isNull);
    expect(openedPath, isNotNull);
    expect(await File(openedPath!).readAsBytes(), allBytes);
  });

  test('downloadAndInstallUpdate deletes APK and aborts on SHA-256 mismatch',
      () async {
    final apkBytes = utf8.encode('corrupted-apk-bytes');
    final tempDir = await Directory.systemTemp.createTemp('ppgs_update_bad_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final client = MockClient.streaming((request, _) async {
      final path = request.url.path;
      if (path.endsWith('/releases/latest')) {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({
                'tag_name': 'v1.2.0',
                'body': 'Bad digest test',
                'html_url': 'https://example.com/v1.2.0',
                'assets': [
                  {
                    'name': 'ppgs-asset-mobile-v1.2.0.apk',
                    'size': apkBytes.length,
                    'browser_download_url':
                        'https://example.com/ppgs-asset-mobile-v1.2.0.apk',
                  },
                  {
                    'name': 'SHA256SUMS.txt',
                    'size': 100,
                    'browser_download_url': 'https://example.com/SHA256SUMS.txt',
                  },
                ],
              }),
            ),
          ),
          200,
        );
      }
      if (path.endsWith('.apk')) {
        return http.StreamedResponse(
          Stream.value(apkBytes),
          200,
          contentLength: apkBytes.length,
        );
      }
      return http.StreamedResponse(
        Stream.value(
          utf8.encode('${'0' * 64}  ppgs-asset-mobile-v1.2.0.apk\n'),
        ),
        200,
      );
    });

    var opened = false;
    final service = UpdateService(
      config: testConfig,
      httpClient: client,
      getCurrentVersion: () async => '1.0.0',
      getTempDirectory: () async => tempDir,
      isAndroidPlatform: true,
      openApkFile: (_) async {
        opened = true;
      },
    );

    await service.checkForUpdates(silent: false);
    final result = await service.downloadAndInstallUpdate();

    expect(result.started, isFalse);
    expect(result.error, contains('SHA-256'));
    expect(opened, isFalse);
    expect(tempDir.listSync(), isEmpty);
  });
}
