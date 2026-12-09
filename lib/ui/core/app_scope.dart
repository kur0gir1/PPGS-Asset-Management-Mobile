import 'package:flutter/widgets.dart';

import '../../data/repositories/asset_repository.dart';
import '../../data/repositories/repair_repository.dart';
import '../../data/services/pdf_report_service.dart';
import '../../data/services/sync_service.dart';
import '../../data/services/update_service.dart';
import '../features/auth/view_models/auth_view_model.dart';
import 'theme_controller.dart';

class AppServices {
  const AppServices({
    required this.authViewModel,
    required this.assetRepository,
    required this.repairRepository,
    required this.pdfReportService,
    required this.syncService,
    required this.updateService,
    required this.themeController,
  });

  final AuthViewModel authViewModel;
  final AssetRepository assetRepository;
  final RepairRepository repairRepository;
  final PdfReportService pdfReportService;
  final SyncService syncService;
  final UpdateService updateService;
  final ThemeController themeController;
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.services,
    required super.child,
  });

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
