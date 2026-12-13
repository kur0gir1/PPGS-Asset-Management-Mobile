import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ppgs_asset_management_mobile/app.dart';
import 'package:ppgs_asset_management_mobile/core/config/app_config.dart';
import 'package:ppgs_asset_management_mobile/data/local/offline_database.dart';
import 'package:ppgs_asset_management_mobile/data/models/user_profile.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/asset_repository.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/auth_repository.dart';
import 'package:ppgs_asset_management_mobile/data/repositories/repair_repository.dart';
import 'package:ppgs_asset_management_mobile/data/services/api_client.dart';
import 'package:ppgs_asset_management_mobile/data/services/pdf_report_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/secure_storage_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/supabase_rpc_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/sync_service.dart';
import 'package:ppgs_asset_management_mobile/data/services/update_service.dart';
import 'package:ppgs_asset_management_mobile/ui/core/app_scope.dart';
import 'package:ppgs_asset_management_mobile/ui/core/theme_controller.dart';
import 'package:ppgs_asset_management_mobile/ui/features/auth/view_models/auth_view_model.dart';
import 'package:ppgs_asset_management_mobile/ui/features/scanner/view_models/scanner_view_model.dart';
import 'package:ppgs_asset_management_mobile/ui/features/scanner/views/room_inventory_sheet.dart';
import 'package:ppgs_asset_management_mobile/ui/features/scanner/views/scanned_asset_sheet.dart';
import 'package:ppgs_asset_management_mobile/ui/features/scanner/views/scanner_screen.dart';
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

Future<
    ({
      AppServices services,
      OfflineDatabase db,
      StreamController<List<ConnectivityResult>> conn,
    })> _buildTestServices({UserProfile? signedInUser}) async {
  final storage = _InMemoryStorage();
  if (signedInUser != null) {
    await storage.write(ApiClient.tokenStorageKey, 'test-jwt');
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
    await storage.write(
      ApiClient.userStorageKey,
      jsonEncode(signedInUser.toJson()),
    );
  }

  const config = AppConfig(
    apiOrigin: 'https://ppgs-assetory.vercel.app',
    supabaseUrl: 'https://example.supabase.co',
    supabasePublishableKey: 'sb_publishable_test',
  );

  final offlineDb = await OfflineDatabase.open(
    factory: databaseFactoryFfi,
    dbPath: inMemoryDatabasePath,
  );

  final mockClient = MockClient((request) async {
    if (request.url.path == '/api/asset') {
      return http.Response(
        jsonEncode([
          {
            'id': 1,
            'asset_code': 'IT-0001',
            'name': 'Desktop PC',
            'status': 'in_use',
            'room_id': 10,
            'room_name': 'Lab 1',
            'category_name': 'IT Equipment',
            'quantity': 2,
          },
        ]),
        200,
      );
    }
    if (request.url.path == '/api/room') {
      return http.Response(
        jsonEncode([
          {'id': 10, 'room_name': 'Lab 1', 'building_name': 'Main'},
        ]),
        200,
      );
    }
    if (request.url.path == '/api/category') {
      return http.Response(
        jsonEncode([
          {'id': 1, 'name': 'IT Equipment'},
        ]),
        200,
      );
    }
    if (request.url.path == '/api/sync/status') {
      return http.Response(
        jsonEncode({'isOnline': true, 'mode': 'online'}),
        200,
      );
    }
    if (request.url.path == '/api/repair-request/summary') {
      return http.Response(
        jsonEncode({
          'total': 4,
          'pending_count': 2,
          'active_count': 1,
          'completed_count': 1,
          'condemned_count': 0,
          'flagged_30_count': 0,
        }),
        200,
      );
    }
    return http.Response('{}', 200);
  });

  final apiClient = ApiClient(
    config: config,
    storage: storage,
    httpClient: mockClient,
  );
  final supabaseRpc = SupabaseRpcService(config: config, httpClient: mockClient);
  final authRepo = AuthRepository(
    apiClient: apiClient,
    supabaseRpc: supabaseRpc,
    storage: storage,
    offlineDb: offlineDb,
  );
  final assetRepo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);
  final repairRepo = RepairRepository(
    apiClient: apiClient,
    assetRepository: assetRepo,
    offlineDb: offlineDb,
  );
  final conn = StreamController<List<ConnectivityResult>>.broadcast();
  final syncService = SyncService(
    offlineDb: offlineDb,
    assetRepository: assetRepo,
    repairRepository: repairRepo,
    connectivityStream: conn.stream,
  );
  final updateService = UpdateService(
    config: config,
    httpClient: mockClient,
    getCurrentVersion: () async => '1.0.0',
  );
  final authVm = AuthViewModel(authRepository: authRepo, apiClient: apiClient);
  await authVm.bootstrap();
  final themeController = ThemeController(storage: storage);

  return (
    services: AppServices(
      authViewModel: authVm,
      assetRepository: assetRepo,
      repairRepository: repairRepo,
      pdfReportService: const PdfReportService(),
      syncService: syncService,
      updateService: updateService,
      themeController: themeController,
    ),
    db: offlineDb,
    conn: conn,
  );
}

Future<void> _setMobileViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1.0;
}

Future<void> _settleWithRealIsolates(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  sqfliteFfiInit();

  testWidgets('Login screen toggles to Create Account and handles Office labels',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(() => _buildTestServices()))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);

      final toggleFinder = find.text('New to PPGS? Create an account');
      await tester.ensureVisible(toggleFinder);
      await tester.tap(toggleFinder);
      await _settleWithRealIsolates(tester);

      expect(find.text('Create Account'), findsWidgets);
      expect(find.text('First name'), findsOneWidget);

      final officeFinder = find.text('Office');
      await tester.ensureVisible(officeFinder);
      await tester.tap(officeFinder);
      await _settleWithRealIsolates(tester);
      expect(find.text('Office name'), findsOneWidget);
      expect(find.text('Contact person (Optional)'), findsOneWidget);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Admin sees 4 tabs including Repair', (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 1,
          username: 'admin1',
          firstName: 'Admin',
          lastName: 'User',
          role: 'admin',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.text('Dashboard Overview'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Scanner'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);
      expect(find.text('Repair'), findsOneWidget);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Student Assistant sees 3 view-only tabs (no Repair tab)',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 2,
          username: 'sa1',
          firstName: 'SA',
          lastName: 'User',
          role: 'student_assistant',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Scanner'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);
      expect(find.text('Repair'), findsNothing);
      expect(find.text('Edit Status'), findsNothing);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Teacher routes directly to Repair 3-step wizard and validates Step 2',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 3,
          username: 'teacher1',
          firstName: 'Maria',
          lastName: 'Santos',
          role: 'teacher',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.text('Submit a repair request'), findsOneWidget);
      expect(find.text('Asset & Location'), findsOneWidget);

      await tester.ensureVisible(find.text('Next step'));
      await tester.pump();
      await tester.tap(find.text('Next step'));
      await _settleWithRealIsolates(tester);

      expect(find.text('Issue Details'), findsOneWidget);

      await tester.ensureVisible(find.text('Next step'));
      await tester.pump();
      await tester.tap(find.text('Next step'));
      await _settleWithRealIsolates(tester);
      expect(
        find.text('Please enter an issue description before continuing.'),
        findsWidgets,
      );
      expect(find.text('Verify & Submit'), findsNothing);

      await tester.enterText(
        find.byType(TextField).first,
        'Projector lamp flickers intermittently',
      );
      await tester.ensureVisible(find.text('Next step'));
      await tester.pump();
      await tester.tap(find.text('Next step'));
      await _settleWithRealIsolates(tester);

      expect(find.text('Verify & Submit'), findsOneWidget);
      expect(find.text('Submit request'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  test('shouldScannerCameraRun runs camera only when actively on scanner', () {
    expect(
      shouldScannerCameraRun(
        currentPath: '/scanner',
        isRoomDeepLink: false,
        appResumed: true,
        modalOpen: false,
      ),
      isTrue,
    );
    expect(
      shouldScannerCameraRun(
        currentPath: '/room/42',
        isRoomDeepLink: true,
        appResumed: true,
        modalOpen: false,
      ),
      isTrue,
    );

    for (final path in [
      '/home',
      '/catalog',
      '/repair',
      '/settings',
      '/asset/10',
    ]) {
      expect(
        shouldScannerCameraRun(
          currentPath: path,
          isRoomDeepLink: false,
          appResumed: true,
          modalOpen: false,
        ),
        isFalse,
      );
    }

    expect(
      shouldScannerCameraRun(
        currentPath: '/scanner',
        isRoomDeepLink: false,
        appResumed: false,
        modalOpen: false,
      ),
      isFalse,
    );
    expect(
      shouldScannerCameraRun(
        currentPath: '/scanner',
        isRoomDeepLink: false,
        appResumed: true,
        modalOpen: true,
      ),
      isFalse,
    );
  });

  testWidgets(
      'Home Settings button opens Settings with Appearance, Sync, Updates, and Logout',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 1,
          username: 'admin1',
          firstName: 'Admin',
          lastName: 'User',
          role: 'admin',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.byTooltip('Settings'), findsOneWidget);
      expect(find.textContaining('Check for updates'), findsNothing);

      await tester.tap(find.byTooltip('Settings'));
      await _settleWithRealIsolates(tester);

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Offline Backup & Sync'), findsOneWidget);
      expect(find.text('App Updates'), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await _settleWithRealIsolates(tester);
      expect(harness.services.themeController.themeMode, ThemeMode.dark);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets(
      'Repair hides updates without moved text and allows opening Settings',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 3,
          username: 'teacher1',
          firstName: 'Maria',
          lastName: 'Santos',
          role: 'teacher',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.textContaining('Check for updates'), findsNothing);
      expect(find.textContaining('moved'), findsNothing);
      expect(find.byTooltip('Settings'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await _settleWithRealIsolates(tester);

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Teacher Repair Desk hides browsable Asset picker and shows UnifiedTopNavBar',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 3,
          username: 'teacher1',
          firstName: 'Maria',
          lastName: 'Santos',
          role: 'teacher',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.text('Repair Desk'), findsOneWidget);
      expect(find.text('Asset (Optional)'), findsNothing);
      expect(find.text('Quick Asset Code / QR Lookup (Optional)'), findsOneWidget);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Settings displays 7-day session indicator and Office role filters unassigned rooms',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 4,
          username: 'office_lab',
          firstName: 'Lab',
          lastName: 'Office',
          role: 'office',
          roomIds: [99],
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      // Room 10 asset from mock API must not appear for Office user scoped to room [99].
      expect(find.text('Desktop PC'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('No assets available for your account.'),
        200,
      );
      expect(find.text('No assets available for your account.'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await _settleWithRealIsolates(tester);
      expect(find.textContaining('Session valid until'), findsOneWidget);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Home SYSTEM OVERVIEW renders Total Assets & Repair Reports hierarchy',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 1,
          username: 'admin1',
          firstName: 'Admin',
          lastName: 'User',
          role: 'admin',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      expect(find.text('SYSTEM OVERVIEW'), findsOneWidget);
      expect(find.text('Total Assets'), findsOneWidget);
      expect(find.text('Repair Reports'), findsOneWidget);
      expect(find.text('2 pending · 1 active'), findsOneWidget);
      expect(find.text('INVENTORY STATUS'), findsOneWidget);
      expect(find.text('ATTENTION & LIFECYCLE'), findsOneWidget);
      expect(find.textContaining('Qty:'), findsNothing);
      expect(find.textContaining('Quantity'), findsNothing);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('Catalog hides Qty and opens filter bottom sheet above floating nav bar',
      (tester) async {
    await _setMobileViewport(tester);
    final harness = (await tester.runAsync(
      () => _buildTestServices(
        signedInUser: const UserProfile(
          id: 1,
          username: 'admin1',
          firstName: 'Admin',
          lastName: 'User',
          role: 'admin',
        ),
      ),
    ))!;
    try {
      await tester.pumpWidget(PpgsAssetApp(services: harness.services));
      await _settleWithRealIsolates(tester);

      await tester.tap(find.text('Category'));
      await _settleWithRealIsolates(tester);

      expect(find.text('Asset Category'), findsOneWidget);
      expect(find.textContaining('Qty:'), findsNothing);

      await tester.tap(find.text('Status: All'));
      await _settleWithRealIsolates(tester);

      expect(find.text('Filter by Status'), findsOneWidget);
      final retiredOption = find.text('Retired');
      expect(retiredOption, findsOneWidget);
      // Verify the modal option is rendered above the floating nav bar (hit-testable).
      await tester.tap(retiredOption);
      await _settleWithRealIsolates(tester);
      expect(find.text('Status: Retired'), findsOneWidget);
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });

  testWidgets('RoomInventorySheet and ScannedAssetSheet render no Quantity and show 2 asset cards',
      (tester) async {
    await _setMobileViewport(tester);
    final storage = _InMemoryStorage();
    await storage.write(ApiClient.tokenStorageKey, 'test-jwt');
    await storage.write(
      ApiClient.sessionCreatedAtStorageKey,
      DateTime.now().toUtc().toIso8601String(),
    );
    final offlineDb = (await tester.runAsync(
      () => OfflineDatabase.open(
        factory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      ),
    ))!;
    final mockClient = MockClient((req) async {
      if (req.url.path == '/api/asset') {
        return http.Response(
          jsonEncode([
            {
              'id': 9,
              'asset_code': 'ET-0003',
              'name': 'Pedestal fan',
              'status': 'under_maintenance',
              'room_id': 213,
              'room_name': 'Atrium',
              'building_name': 'College Building',
              'floor_name': '1',
              'quantity': 2,
            },
            {
              'id': 10,
              'asset_code': 'ET-0004',
              'name': 'Pedestal fan',
              'status': 'in_use',
              'room_id': 213,
              'room_name': 'Atrium',
              'building_name': 'College Building',
              'floor_name': '1',
              'quantity': 1,
            },
          ]),
          200,
        );
      }
      if (req.url.path == '/api/room') {
        return http.Response(
          jsonEncode([
            {
              'id': 213,
              'room_name': 'Atrium',
              'building_name': 'College Building',
              'floor_name': '1',
            },
          ]),
          200,
        );
      }
      return http.Response('[]', 200);
    });
    final apiClient = ApiClient(
      config: const AppConfig(
        apiOrigin: 'https://ppgs-assetory.vercel.app',
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_test',
      ),
      storage: storage,
      httpClient: mockClient,
    );
    final repo = AssetRepository(apiClient: apiClient, offlineDb: offlineDb);
    final vm = ScannerViewModel(
      assetRepository: repo,
      pdfReportService: const PdfReportService(),
    );
    const adminUser = UserProfile(
      id: 1,
      username: 'admin1',
      firstName: 'Admin',
      lastName: 'User',
      role: 'admin',
    );
    await tester.runAsync(() => vm.loadRoomById(213, adminUser));

    final harness = (await tester.runAsync(
      () => _buildTestServices(signedInUser: adminUser),
    ))!;

    try {
      await tester.pumpWidget(
        AppScope(
          services: harness.services,
          child: MaterialApp(
            home: Scaffold(
              body: ListenableBuilder(
                listenable: vm,
                builder: (context, _) => vm.foundAsset != null
                    ? ScannedAssetSheet(
                        viewModel: vm,
                        onSaveStatus: (_, _) async {},
                        onExportPdf: () {},
                        onRescan: () {},
                      )
                    : RoomInventorySheet(
                        viewModel: vm,
                        onSaveStatus: (_, _) async {},
                        onClose: () {},
                      ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('2 Assets'), findsOneWidget);
      expect(find.textContaining('Unit'), findsNothing);
      expect(find.text('ET-0003'), findsOneWidget);
      expect(find.textContaining('Quantity'), findsNothing);

      // Scroll down to verify the second asset card is also rendered individually.
      final verticalScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('ET-0004'),
        200,
        scrollable: verticalScrollable,
      );
      expect(find.text('ET-0004'), findsOneWidget);
      expect(find.textContaining('Quantity'), findsNothing);

      // Scroll back up to tap View Full Details on the first card.
      await tester.scrollUntilVisible(
        find.text('View Full Details').first,
        -200,
        scrollable: verticalScrollable,
      );
      await tester.tap(find.text('View Full Details').first);
      await tester.pump();

      expect(find.text('ASSET INFORMATION'), findsOneWidget);
      expect(find.textContaining('Quantity'), findsNothing);
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Scan Another QR'), findsOneWidget);
    } finally {
      vm.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() async {
        await offlineDb.close();
        await harness.conn.close();
        harness.services.syncService.dispose();
        await harness.db.close();
      });
    }
  });
}
