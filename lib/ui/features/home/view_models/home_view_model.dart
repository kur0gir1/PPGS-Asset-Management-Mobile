import 'package:flutter/foundation.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/repair_request.dart';
import '../../../../data/models/sync_status.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/asset_repository.dart';
import '../../../../data/repositories/repair_repository.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this._assetRepository,
    this._repairRepository,
  });

  final AssetRepository _assetRepository;
  final RepairRepository? _repairRepository;

  List<Asset> _assets = const [];
  List<Asset> get assets => _assets;

  SyncStatus? _syncStatus;
  SyncStatus? get syncStatus => _syncStatus;

  RepairReportsSummary _reportsSummary = RepairReportsSummary.empty;
  RepairReportsSummary get reportsSummary => _reportsSummary;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> load(UserProfile user) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final reportsFuture = _repairRepository != null
          ? _repairRepository
              .fetchRepairReportsSummary(user)
              .catchError((_) => RepairReportsSummary.empty)
          : Future<RepairReportsSummary>.value(RepairReportsSummary.empty);
      final results = await Future.wait([
        _assetRepository.fetchAllAssets(user),
        _assetRepository.fetchSyncStatus(),
        reportsFuture,
      ]);
      _assets = results[0] as List<Asset>;
      _syncStatus = results[1] as SyncStatus;
      _reportsSummary = results[2] as RepairReportsSummary;
    } catch (err) {
      _error = err.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  int countByStatuses(List<String> targets) {
    var count = 0;
    for (final asset in _assets) {
      final normalized = normalizeAssetStatusKey(asset.status);
      if (targets.contains(normalized)) count++;
    }
    return count;
  }

  int get totalAssets => _assets.length;
  int get inUseCount => countByStatuses(['in_use']);
  int get inStockCount => countByStatuses(['in_stock']);
  int get orderedCount => countByStatuses(['ordered']);
  int get onDeliveryCount => countByStatuses(['on_delivery']);
  int get maintenanceCount =>
      countByStatuses(['maintenance', 'under_maintenance']);
  int get retiredCount => countByStatuses(['retired']);

  int get totalReportsCount => _reportsSummary.total;
  int get pendingReportsCount => _reportsSummary.pendingCount;
  int get activeReportsCount => _reportsSummary.activeCount;
  int get flaggedReplacementCount => _reportsSummary.flagged30Count;
}
