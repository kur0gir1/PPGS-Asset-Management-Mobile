import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'data/local/offline_database.dart';
import 'data/repositories/asset_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/repair_repository.dart';
import 'data/services/api_client.dart';
import 'data/services/pdf_report_service.dart';
import 'data/services/secure_storage_service.dart';
import 'data/services/supabase_rpc_service.dart';
import 'data/services/sync_service.dart';
import 'data/services/update_service.dart';
import 'ui/core/app_scope.dart';
import 'ui/core/theme_controller.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load .env if bundled; falls back gracefully when --dart-define is used.
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {}

  final config = AppConfig.fromEnvironment();
  final storage = FlutterSecureStorageService();
  final offlineDb = await OfflineDatabase.open(webStorage: storage);
  final apiClient = ApiClient(
    config: config,
    storage: storage,
    onSessionCleared: offlineDb.clearEntityCaches,
  );
  final supabaseRpc = SupabaseRpcService(config: config);
  const pdfReportService = PdfReportService();

  final authRepository = AuthRepository(
    apiClient: apiClient,
    supabaseRpc: supabaseRpc,
    storage: storage,
    offlineDb: offlineDb,
  );
  final assetRepository = AssetRepository(
    apiClient: apiClient,
    offlineDb: offlineDb,
  );
  final repairRepository = RepairRepository(
    apiClient: apiClient,
    assetRepository: assetRepository,
    offlineDb: offlineDb,
  );
  final syncService = SyncService(
    offlineDb: offlineDb,
    assetRepository: assetRepository,
    repairRepository: repairRepository,
  );
  final updateService = UpdateService(config: config);
  final authViewModel = AuthViewModel(
    authRepository: authRepository,
    apiClient: apiClient,
  );
  final themeController = ThemeController(storage: storage);

  await Future.wait([
    authViewModel.bootstrap(),
    themeController.load(),
  ]);

  final services = AppServices(
    authViewModel: authViewModel,
    assetRepository: assetRepository,
    repairRepository: repairRepository,
    pdfReportService: pdfReportService,
    syncService: syncService,
    updateService: updateService,
    themeController: themeController,
  );

  runApp(PpgsAssetApp(services: services));
}
