import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/roles.dart';
import '../local/offline_database.dart';
import '../models/repair_request.dart';
import '../models/user_profile.dart';
import '../repositories/asset_repository.dart';
import '../repositories/repair_repository.dart';
import 'api_client.dart';

/// Synchronizes offline SQLite outbox mutations to the backend and refreshes
/// local SQLite caches from Supabase (authoritative source of truth).
class SyncService extends ChangeNotifier {
  SyncService({
    required this._offlineDb,
    required this._assetRepository,
    required this._repairRepository,
    Stream<List<ConnectivityResult>>? connectivityStream,
  })  : _connectivityStream =
            connectivityStream ?? Connectivity().onConnectivityChanged;

  final OfflineDatabase _offlineDb;
  final AssetRepository _assetRepository;
  final RepairRepository _repairRepository;
  final Stream<List<ConnectivityResult>> _connectivityStream;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  UserProfile? _activeUser;

  bool _isOnline = true;
  bool get isOnline => _isOnline;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  int _pendingCount = 0;
  int get pendingCount => _pendingCount;

  DateTime? _lastSyncedAt;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  String? _lastSyncError;
  String? get lastSyncError => _lastSyncError;

  Future<void> bindUser(UserProfile? user) async {
    _activeUser = user;
    await _connectivitySub?.cancel();
    _connectivitySub = null;

    if (user == null) {
      _pendingCount = 0;
      _lastSyncedAt = null;
      _lastSyncError = null;
      notifyListeners();
      return;
    }

    await refreshStatus(user);

    _connectivitySub = _connectivityStream.listen((results) {
      final hasConnection = results.any((r) => r != ConnectivityResult.none);
      if (hasConnection && _activeUser != null) {
        _isOnline = true;
        notifyListeners();
        unawaited(syncNow(_activeUser!));
      } else if (!hasConnection) {
        _isOnline = false;
        notifyListeners();
      }
    });
  }

  Future<void> refreshStatus(UserProfile user) async {
    _pendingCount = await _offlineDb.getPendingOutboxCount(user.id);
    _lastSyncedAt = await _offlineDb.getLastSyncedAt();
    notifyListeners();
  }

  void markOffline() {
    if (_isOnline) {
      _isOnline = false;
      notifyListeners();
    }
  }

  void markOnline() {
    if (!_isOnline) {
      _isOnline = true;
      notifyListeners();
    }
  }

  /// Drains pending outbox mutations in FIFO order and refreshes local SQLite
  /// from Supabase so remote remains the authoritative source of truth.
  Future<({int syncedCount, int failedCount, bool stillOffline})> syncNow(
    UserProfile user,
  ) async {
    if (_isSyncing) {
      return (syncedCount: 0, failedCount: 0, stillOffline: !_isOnline);
    }

    _isSyncing = true;
    _lastSyncError = null;
    notifyListeners();

    var syncedCount = 0;
    var failedCount = 0;
    var stillOffline = false;

    try {
      final items = await _offlineDb.getPendingOutboxItems(user.id);

      for (final item in items) {
        try {
          if (item.operationType == OutboxOperationType.updateAssetStatus) {
            final assetId = item.entityId;
            final newStatus = item.payload['status']?.toString() ?? '';
            if (assetId == null || newStatus.isEmpty) {
              await _offlineDb.markOutboxPermanentFailure(
                item.id,
                'Invalid queued status update.',
              );
              failedCount++;
              continue;
            }
            await _assetRepository.pushStatusUpdateOnline(
              assetId: assetId,
              newStatus: newStatus,
              user: user,
            );
            await _offlineDb.deleteOutboxItem(item.id);
            syncedCount++;
          } else if (item.operationType ==
              OutboxOperationType.submitRepairRequest) {
            final payload = RepairRequestPayload(
              message: (item.payload['message'] ?? '').toString(),
              location: item.payload['location']?.toString(),
              assetId: (item.payload['asset_id'] as num?)?.toInt(),
              assetCode: item.payload['asset_code']?.toString(),
              assetName: item.payload['asset_name']?.toString(),
              roomId: (item.payload['room_id'] as num?)?.toInt(),
              roomName: item.payload['room_name']?.toString(),
              buildingName: item.payload['building_name']?.toString(),
            );

            RepairImageAttachment? attachment;
            if (item.attachmentBytes != null &&
                item.attachmentBytes!.isNotEmpty) {
              attachment = RepairImageAttachment(
                bytes: item.attachmentBytes!,
                filename: item.attachmentFilename ?? 'repair-request.jpg',
                contentType: item.attachmentMime ?? 'image/jpeg',
              );
            }

            await _repairRepository.pushRepairRequestOnline(
              payload: payload,
              image: attachment,
            );
            await _offlineDb.deleteOutboxItem(item.id);
            syncedCount++;
          } else {
            await _offlineDb.markOutboxPermanentFailure(
              item.id,
              'Unknown outbox operation: ${item.operationType}',
            );
            failedCount++;
          }
        } on ApiException catch (e) {
          if (e.isNetworkError) {
            await _offlineDb.markOutboxRetry(item.id, e.message);
            _isOnline = false;
            stillOffline = true;
            _lastSyncError = e.message;
            break;
          }
          if (e.statusCode == 401) {
            _lastSyncError = e.message;
            break;
          }
          await _offlineDb.markOutboxPermanentFailure(item.id, e.message);
          _lastSyncError = e.message;
          failedCount++;
        }
      }

      if (!stillOffline) {
        try {
          // Reconcile local mirror with Supabase authoritative state using user RBAC.
          if (canAccessInventoryRole(user.role)) {
            final scopedAssets = await _assetRepository.fetchAllAssets(user);
            await Future.wait([
              _assetRepository.fetchRooms(user),
              _assetRepository.fetchCategories(user, scopedAssets: scopedAssets),
            ]);
          } else if (canSubmitRepairRequestRole(user.role)) {
            await _assetRepository.fetchRooms(user, forRepair: true);
          }
          _isOnline = true;
          await _offlineDb.setLastSyncedAt(DateTime.now().toUtc());
        } on ApiException catch (e) {
          if (e.isNetworkError) {
            _isOnline = false;
            stillOffline = true;
          }
        }
      }

      _pendingCount = await _offlineDb.getPendingOutboxCount(user.id);
      _lastSyncedAt = await _offlineDb.getLastSyncedAt();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }

    return (
      syncedCount: syncedCount,
      failedCount: failedCount,
      stillOffline: stillOffline,
    );
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }
}
