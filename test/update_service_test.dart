import 'dart:convert';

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
}
