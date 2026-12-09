import 'package:flutter/foundation.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/sync_status.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/asset_repository.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._assetRepository});

  final AssetRepository _assetRepository;

  List<Asset> _assets = const [];
  List<Asset> get assets => _assets;

  SyncStatus? _syncStatus;
  SyncStatus? get syncStatus => _syncStatus;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> load(UserProfile user) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _assetRepository.fetchAllAssets(user),
        _assetRepository.fetchSyncStatus(),
      ]);
      _assets = results[0] as List<Asset>;
      _syncStatus = results[1] as SyncStatus;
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
}
