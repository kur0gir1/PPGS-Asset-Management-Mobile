import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ppgs_asset_management_mobile/core/config/app_config.dart';
import 'package:ppgs_asset_management_mobile/data/local/offline_database.dart';
import 'package:ppgs_asset_management_mobile/data/models/repair_request.dart';
import 'package:ppgs_asset_management_mobile/data/models/user_profile.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/asset_repository.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/repair_repository.dart';
import 'package:ppgs_asset_management_mobile/data/services/api_client.dart';
import 'package:ppgs_asset_management_mobile/data/services/secure_storage_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/sync_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryStorage implements KeyValueStorage {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

void main() {
  sqfliteFfiInit();

  const testConfig = AppConfig(
    apiOrigin: 'https://ppgs-assetory.vercel.app',
    supabaseUrl: 'https://example.supabase.co',
    supabasePublishableKey: 'sb_publishable_test',
  );

  const teacherUser = UserProfile(
    id: 9,
    username: 'teacher1',
    firstName: 'Maria',
    lastName: 'Cruz',
    role: 'teacher',
  );

  const studentAssistantUser = UserProfile(
    id: 10,
    username: 'sa1',
    firstName: 'Juan',
    lastName: 'Dela Cruz',
    role: 'student_assistant',
  );

  test('validateAttachment enforces <= 5MB and allowed image MIME/extensions',
      () {
    final valid = RepairRepository.validateAttachment(
      RepairImageAttachment(
        bytes: Uint8List.fromList([1, 2, 3]),
        filename: 'photo.JPG',
        contentType: 'image/jpeg',
      ),
    );
    expect(valid.filename, 'photo.jpg');
    expect(valid.contentType, 'image/jpeg');

    expect(
      () => RepairRepository.validateAttachment(
        RepairImageAttachment(
          bytes: Uint8List.fromList([1, 2, 3]),
          filename: 'document.pdf',
          contentType: 'application/pdf',
        ),
      ),
      throwsA(isA<ApiException>()),
    );

    expect(
      () => RepairRepository.validateAttachment(
        RepairImageAttachment(
          bytes: Uint8List(RepairRepository.maxImageBytes + 1),
          filename: 'huge.jpg',
          contentType: 'image/jpeg',
        ),
      ),
      throwsA(isA<ApiException>()),
    );
  });

  test('student_assistant is blocked from submitting repair requests', () async {
    final storage = _InMemoryStorage();
    await storage.write(ApiClient.tokenStorageKey, 'jwt-token');
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
    final offlineDb = await OfflineDatabase.open(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );
    final assetRepo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);
    final repairRepo = RepairRepository(
      apiClient: apiClient,
      assetRepository: assetRepo,
      offlineDb: offlineDb,
    );

    await expectLater(
      repairRepo.submitRepairRequest(
        payload: const RepairRequestPayload(message: 'Broken fan'),
        user: studentAssistantUser,
      ),
      throwsA(isA<ApiException>()),
    );

    await offlineDb.close();
  });

  test('offline repair request with photo queues in SQLite and syncs via multipart later',
      () async {
    final storage = _InMemoryStorage();
    await storage.write(ApiClient.tokenStorageKey, 'jwt-token');
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
    final offlineDb = await OfflineDatabase.open(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );

    var online = false;
    var receivedMultipart = false;
    var receivedAssetImageField = false;

    final client = MockClient.streaming((request, bodyStream) async {
      if (!online) {
        throw const SocketException('Offline');
      }
      if (request.method == 'POST' && request.url.path == '/api/notification') {
        final contentType = request.headers['content-type'] ?? '';
        receivedMultipart = contentType.contains('multipart/form-data');
        final bytes = await bodyStream.toBytes();
        final bodyString = utf8.decode(bytes, allowMalformed: true);
        receivedAssetImageField = bodyString.contains('name="asset_image"');

        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({
                'message': 'Notification report submitted',
                'notification': {
                  'id': 501,
                  'request_code': 'RR-2026-0001',
                  'status': 'Pending',
                  'message': 'AC leaking water',
                },
              }),
            ),
          ),
          201,
        );
      }
      if (request.method == 'GET') {
        return http.StreamedResponse(
          Stream.value(utf8.encode('[]')),
          200,
        );
      }
      return http.StreamedResponse(Stream.value(utf8.encode('{}')), 404);
    });

    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: client,
    );
    final assetRepo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);
    final repairRepo = RepairRepository(
      apiClient: apiClient,
      assetRepository: assetRepo,
      offlineDb: offlineDb,
    );
    final connectivityController =
        StreamController<List<ConnectivityResult>>.broadcast();
    final syncService = SyncService(
      offlineDb: offlineDb,
      assetRepository: assetRepo,
      repairRepository: repairRepo,
      connectivityStream: connectivityController.stream,
    );

    final queued = await repairRepo.submitRepairRequest(
      payload: const RepairRequestPayload(
        message: 'AC leaking water',
        location: 'Room 204',
        assetCode: 'AC-0010',
      ),
      user: teacherUser,
      image: RepairImageAttachment(
        bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        filename: 'leak.jpg',
        contentType: 'image/jpeg',
      ),
    );

    expect(queued.queuedOffline, isTrue);
    expect(await offlineDb.getPendingOutboxCount(teacherUser.id), 1);

    online = true;
    final syncRes = await syncService.syncNow(teacherUser);
    expect(syncRes.syncedCount, 1);
    expect(syncRes.failedCount, 0);
    expect(receivedMultipart, isTrue);
    expect(receivedAssetImageField, isTrue);
    expect(await offlineDb.getPendingOutboxCount(teacherUser.id), 0);

    await connectivityController.close();
    syncService.dispose();
    await offlineDb.close();
  });
}
