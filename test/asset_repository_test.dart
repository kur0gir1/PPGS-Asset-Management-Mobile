import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ppgs_asset_management_mobile/core/config/app_config.dart';
import 'package:ppgs_asset_management_mobile/data/local/offline_database.dart';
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

  const adminUser = UserProfile(
    id: 1,
    username: 'admin',
    firstName: 'PPGS',
    lastName: 'Admin',
    role: 'admin',
  );

  Map<String, dynamic> sampleAssetJson({String status = 'in_use'}) => {
        'id': 42,
        'asset_details_id': 100,
        'asset_code': 'IT-0042',
        'name': 'Dell Latitude 5430',
        'subcategory': 'Laptop',
        'brand': 'Dell',
        'serial_number': 'SN-5430-ABC',
        'description': 'Admin office laptop',
        'price': 55000,
        'quantity': 2,
        'status': status,
        'category_id': 5,
        'category_name': 'IT Equipment',
        'room_id': 12,
        'room_name': 'PPGS Office',
        'floor_name': '1st Floor',
        'building_name': 'Main Building',
        'supplier_id': 3,
        'supplier_name': 'TechCorp',
        'date_purchased': '2025-01-15',
        'specifications': [
          {'spec_name': 'RAM', 'spec_value': '16GB'},
        ],
      };

  test('updateAssetStatus preserves non-status fields and omits date/warranty/image',
      () async {
    final storage = _InMemoryStorage();
    await storage.write(ApiClient.tokenStorageKey, 'jwt-token');
    final offlineDb = await OfflineDatabase.open(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );

    String currentStatus = 'in_use';
    Map<String, dynamic>? capturedPatchBody;

    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/asset/42') {
        return http.Response(
          jsonEncode(sampleAssetJson(status: currentStatus)),
          200,
        );
      }
      if (request.method == 'PATCH' &&
          request.url.path == '/api/asset/update/42') {
        capturedPatchBody =
            jsonDecode(request.body) as Map<String, dynamic>;
        currentStatus = capturedPatchBody!['status'].toString();
        return http.Response(jsonEncode({'message': 'Asset updated'}), 200);
      }
      return http.Response('Not found', 404);
    });

    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: client,
    );
    final repo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);

    final result = await repo.updateAssetStatus(
      assetId: 42,
      newStatus: 'under_maintenance',
      user: adminUser,
    );

    expect(result.queuedOffline, isFalse);
    expect(result.asset.status, 'under_maintenance');
    expect(capturedPatchBody, isNotNull);
    expect(capturedPatchBody!['name'], 'Dell Latitude 5430');
    expect(capturedPatchBody!['brand'], 'Dell');
    expect(capturedPatchBody!['serial_number'], 'SN-5430-ABC');
    expect(capturedPatchBody!['price'], 55000);
    expect(capturedPatchBody!['room_id'], 12);
    expect(capturedPatchBody!['category_id'], 5);
    expect(capturedPatchBody!['specifications'], [
      {'spec_name': 'RAM', 'spec_value': '16GB'},
    ]);
    // Critical preservation check: omitted fields must not be sent.
    expect(capturedPatchBody!.containsKey('date_purchased'), isFalse);
    expect(capturedPatchBody!.containsKey('warranty_months'), isFalse);
    expect(capturedPatchBody!.containsKey('asset_image'), isFalse);

    await offlineDb.close();
  });

  test('offline backup caches assets, queues status update, and syncs to Supabase later',
      () async {
    final storage = _InMemoryStorage();
    await storage.write(ApiClient.tokenStorageKey, 'jwt-token');
    final offlineDb = await OfflineDatabase.open(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );

    var online = true;
    var remoteStatus = 'in_use';
    var patchCount = 0;

    final client = MockClient((request) async {
      if (!online) {
        throw const SocketException('No internet');
      }
      if (request.method == 'GET' && request.url.path == '/api/asset') {
        return http.Response(
          jsonEncode([sampleAssetJson(status: remoteStatus)]),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/asset/42') {
        return http.Response(
          jsonEncode(sampleAssetJson(status: remoteStatus)),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/room') {
        return http.Response(
          jsonEncode([
            {'id': 12, 'room_name': 'PPGS Office', 'building_name': 'Main Building'},
          ]),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/category') {
        return http.Response(
          jsonEncode([{'id': 5, 'name': 'IT Equipment'}]),
          200,
        );
      }
      if (request.method == 'PATCH' &&
          request.url.path == '/api/asset/update/42') {
        patchCount++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        remoteStatus = body['status'].toString();
        return http.Response(jsonEncode({'message': 'Asset updated'}), 200);
      }
      return http.Response('Not found', 404);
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

    // 1. Seed local SQLite cache while online
    final initial = await assetRepo.fetchAllAssets(adminUser);
    expect(initial.length, 1);
    expect(initial.first.status, 'in_use');

    // 2. Go offline: verify read & room inventory still work from SQLite
    online = false;
    final offlineRoom = await assetRepo.fetchRoomInventory(
      roomId: 12,
      user: adminUser,
    );
    expect(offlineRoom.roomName, 'PPGS Office');
    expect(offlineRoom.totalAssets, 1);
    expect(offlineRoom.totalUnits, 2);
    expect(offlineRoom.totalValuation, 110000);

    // 3. Perform status edit offline -> queued in SQLite outbox + optimistic cache
    final queuedResult = await assetRepo.updateAssetStatus(
      assetId: 42,
      newStatus: 'retired',
      user: adminUser,
    );
    expect(queuedResult.queuedOffline, isTrue);
    expect(queuedResult.asset.status, 'retired');
    expect(await offlineDb.getPendingOutboxCount(adminUser.id), 1);

    // 4. Come back online and sync
    online = true;
    final syncResult = await syncService.syncNow(adminUser);
    expect(syncResult.syncedCount, 1);
    expect(syncResult.failedCount, 0);
    expect(syncResult.stillOffline, isFalse);
    expect(patchCount, 1);
    expect(remoteStatus, 'retired');
    expect(await offlineDb.getPendingOutboxCount(adminUser.id), 0);

    await connectivityController.close();
    syncService.dispose();
    await offlineDb.close();
  });

  test('401 response clears session and emits onUnauthorized', () async {
    final storage = _InMemoryStorage();
    await storage.write(ApiClient.tokenStorageKey, 'expired-jwt');
    await storage.write(ApiClient.userStorageKey, '{"id":1,"username":"a"}');
    final offlineDb = await OfflineDatabase.open(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );

    final client = MockClient((_) async {
      return http.Response(jsonEncode({'message': 'Token expired'}), 401);
    });
    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: client,
    );
    final repo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);

    var unauthorizedFired = false;
    final sub = apiClient.onUnauthorized.listen((_) {
      unauthorizedFired = true;
    });

    await expectLater(
      repo.fetchAllAssets(adminUser),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(Duration.zero);

    expect(unauthorizedFired, isTrue);
    expect(await storage.read(ApiClient.tokenStorageKey), isNull);

    await sub.cancel();
    await offlineDb.close();
  });
}
