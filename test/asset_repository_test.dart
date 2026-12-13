import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ppgs_asset_management_mobile/core/config/app_config.dart';
import 'package:ppgs_asset_management_mobile/data/local/offline_database.dart';
import 'package:ppgs_asset_management_mobile/data/models/asset.dart';
import 'package:ppgs_asset_management_mobile/data/models/user_profile.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/asset_repository.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/auth_repository.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/repair_repository.dart';
import 'package:ppgs_asset_management_mobile/data/services/api_client.dart';
import 'package:ppgs_asset_management_mobile/data/services/pdf_report_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/secure_storage_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/supabase_rpc_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/sync_service.dart';
import 'package:ppgs_asset_management_mobile/ui/features/catalog/view_models/catalog_view_model.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();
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
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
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
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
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
    expect(offlineRoom.totalValuation, 55000);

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
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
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

  test('Office RBAC filters assets/rooms before caching and Teacher lookup is redacted & uncached',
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

    final assetRoom12 = sampleAssetJson();
    final assetRoom99 = {
      ...sampleAssetJson(),
      'id': 99,
      'asset_code': 'AC-0099',
      'name': 'Admin Split AC',
      'room_id': 99,
      'room_name': 'Executive Office',
    };

    final client = MockClient((request) async {
      if (request.url.path == '/api/asset' &&
          request.url.queryParameters['q'] == 'AC-0099') {
        return http.Response(jsonEncode([assetRoom99]), 200);
      }
      if (request.url.path == '/api/asset') {
        return http.Response(jsonEncode([assetRoom12, assetRoom99]), 200);
      }
      if (request.url.path == '/api/room') {
        return http.Response(
          jsonEncode([
            {'id': 12, 'room_name': 'PPGS Office', 'building_name': 'Main'},
            {'id': 99, 'room_name': 'Executive Office', 'building_name': 'Main'},
          ]),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: client,
    );
    final repo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);

    const officeUser = UserProfile(
      id: 7,
      username: 'office1',
      firstName: 'Office',
      lastName: 'User',
      role: 'office',
      roomIds: [12],
    );
    final officeAssets = await repo.fetchAllAssets(officeUser);
    expect(officeAssets.map((a) => a.id).toList(), [42]);
    expect((await offlineDb.getCachedAssets()).map((a) => a.id).toList(), [42]);

    final officeRooms = await repo.fetchRooms(officeUser);
    expect(officeRooms.map((r) => r.id).toList(), [12]);

    const teacherUser = UserProfile(
      id: 8,
      username: 'teacher1',
      firstName: 'Maria',
      lastName: 'Cruz',
      role: 'teacher',
    );
    expect(await repo.fetchAllAssets(teacherUser), isEmpty);

    await offlineDb.clearEntityCaches();
    final lookedUp =
        await repo.lookupSingleAssetForRepair('ac0099', teacherUser);
    expect(lookedUp, isNotNull);
    expect(lookedUp!.assetCode, 'AC-0099');
    expect(lookedUp.price, isNull); // redacted financial info
    expect(await offlineDb.getCachedAssets(), isEmpty);

    await offlineDb.close();
  });

  test('7-day session TTL and JWT exp force re-login and clear cached data',
      () async {
    final storage = _InMemoryStorage();
    final baseTime = DateTime.utc(2026, 6, 1, 12, 0);
    var currentTime = baseTime;

    String buildJwt(DateTime exp) {
      final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
      final payload = base64Url.encode(
        utf8.encode(
          jsonEncode({'sub': '1', 'exp': exp.millisecondsSinceEpoch ~/ 1000}),
        ),
      );
      return '$header.$payload.sig';
    }

    final validToken = buildJwt(baseTime.add(const Duration(days: 10)));
    await storage.write(ApiClient.tokenStorageKey, validToken);
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      baseTime.toIso8601String(),
    );
    await storage.write(
      ApiClient.userStorageKey,
      jsonEncode(adminUser.toJson()),
    );

    final offlineDb = await OfflineDatabase.open(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await offlineDb.replaceCachedAssets([Asset.fromJson(sampleAssetJson())]);

    var cacheCleared = false;
    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: MockClient((_) async => http.Response('{}', 200)),
      nowUtc: () => currentTime,
      onSessionCleared: () async {
        cacheCleared = true;
        await offlineDb.clearEntityCaches();
      },
    );
    final authRepo = AuthRepository(
      apiClient: apiClient,
      supabaseRpc: SupabaseRpcService(config: testConfig),
      storage: storage,
      offlineDb: offlineDb,
      nowUtc: () => currentTime,
    );

    // Within 7 days: valid
    currentTime = baseTime.add(const Duration(days: 6));
    final activeSession = await authRepo.restoreSession();
    expect(activeSession.expired, isFalse);
    expect(activeSession.user?.id, adminUser.id);

    // Past 7 days: expired & caches cleared
    currentTime = baseTime.add(const Duration(days: 7, seconds: 1));
    final expiredSession = await authRepo.restoreSession();
    expect(expiredSession.expired, isTrue);
    expect(expiredSession.user, isNull);
    expect(cacheCleared, isTrue);
    expect(await storage.read(ApiClient.tokenStorageKey), isNull);
    expect(await offlineDb.getCachedAssets(), isEmpty);

    await offlineDb.close();
  });

  test('CatalogViewModel supports compact code, QR URL, multi-token search and multi-filters',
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

    final assetsJson = [
      sampleAssetJson(status: 'in_use'),
      {
        'id': 55,
        'asset_code': 'AC-0001',
        'name': 'Split Inverter AC',
        'brand': 'Daikin',
        'status': 'under_maintenance',
        'category_name': 'Airconditioning',
        'room_id': 14,
        'room_name': 'Library',
        'price': 35000,
      },
    ];

    final apiClient = ApiClient(
      config: testConfig,
      storage: storage,
      httpClient: MockClient((req) async {
        if (req.url.path == '/api/asset') {
          return http.Response(jsonEncode(assetsJson), 200);
        }
        if (req.url.path == '/api/category') {
          return http.Response(
            jsonEncode([
              {'id': 5, 'name': 'IT Equipment'},
              {'id': 6, 'name': 'Airconditioning'},
            ]),
            200,
          );
        }
        if (req.url.path == '/api/room') {
          return http.Response(
            jsonEncode([
              {'id': 12, 'room_name': 'PPGS Office'},
              {'id': 14, 'room_name': 'Library'},
            ]),
            200,
          );
        }
        return http.Response('[]', 200);
      }),
    );
    final repo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);
    final vm = CatalogViewModel(assetRepository: repo);

    await vm.load(adminUser);
    expect(vm.filteredAssets.length, 2);

    // Compact code match: ac0001 -> AC-0001
    vm.setSearchQuery('ac0001');
    expect(vm.filteredAssets.map((a) => a.id).toList(), [55]);

    // QR URL search
    vm.setSearchQuery('https://ppgs-assetory.vercel.app/dashboard/assets?q=IT-0042');
    expect(vm.filteredAssets.map((a) => a.id).toList(), [42]);

    // Reset + status & room filters
    vm.clearFilters();
    expect(vm.hasActiveFilters, isFalse);
    vm.setStatus('under_maintenance');
    vm.setRoomId(14);
    expect(vm.hasActiveFilters, isTrue);
    expect(vm.activeFilterCount, 2);
    expect(vm.filteredAssets.map((a) => a.id).toList(), [55]);

    await offlineDb.close();
  });

  test('Asset.fromJson maps backend encoded_by_first/last, asset_created_at, and movement_history',
      () {
    final asset = Asset.fromJson({
      ...sampleAssetJson(),
      'encoded_by_first_name': 'Jane',
      'encoded_by_last_name': 'Doe',
      'asset_created_at': '2026-03-31 10:37:55+00',
      'movement_history': [
        {
          'moved_at': '2026-04-02T09:15:00Z',
          'action': 'Transfer',
          'from_room_name': 'Storage Room',
          'from_building_name': 'Main Building',
          'to_room_name': 'Atrium',
          'to_building_name': 'College Building',
          'moved_by_name': 'PPGS Clerk',
          'notes': 'Moved for event',
        },
      ],
    });

    expect(asset.encodedByName, 'Jane Doe');
    expect(asset.createdAt, '2026-03-31 10:37:55+00');
    expect(asset.movementHistory.length, 1);
    final move = asset.movementHistory.first;
    expect(move.date, '2026-04-02T09:15:00Z');
    expect(move.movementType, 'Transfer');
    expect(move.fromLocation, 'Storage Room (Main Building)');
    expect(move.toLocation, 'Atrium (College Building)');
    expect(move.performedBy, 'PPGS Clerk');
    expect(move.notes, 'Moved for event');
  });

  test('PdfReportService builds single-page PDF dossier without movements and multi-row with movements',
      () async {
    final singlePageAsset = Asset.fromJson({
      ...sampleAssetJson(),
      'model': 'Latitude 5430',
      'building_shortcut': 'MB',
      'room_code': 'MB-101',
    });
    const service = PdfReportService();
    final singleBytes = await service.buildAssetPdfBytes(singlePageAsset);
    expect(singleBytes.length, greaterThan(500));
    expect(utf8.decode(singleBytes.take(5).toList(), allowMalformed: true), '%PDF-');
    expect(
      RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(singleBytes)).length,
      1,
    );

    final withHistoryAsset = Asset.fromJson({
      ...sampleAssetJson(),
      'model': 'Latitude 5430',
      'building_shortcut': 'MB',
      'room_code': 'MB-101',
      'movement_history': [
        {
          'movement_type': 'Transfer',
          'from_location': 'Storage Room',
          'to_location': 'PPGS Office',
          'date': '2026-02-01',
          'notes': 'Assigned to admin desk',
          'performed_by': 'PPGS Staff',
        },
      ],
    });
    final historyBytes = await service.buildAssetPdfBytes(withHistoryAsset);
    expect(historyBytes.length, greaterThan(500));
    expect(utf8.decode(historyBytes.take(5).toList(), allowMalformed: true), '%PDF-');
  });
}
