import '../../core/constants/asset_status.dart';
import '../../core/constants/roles.dart';
import '../../core/utils/qr_parser.dart';
import '../local/offline_database.dart';
import '../models/asset.dart';
import '../models/infrastructure.dart';
import '../models/sync_status.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';

class AssetRepository {
  AssetRepository({
    required this._apiClient,
    required this._offlineDb,
  });

  final ApiClient _apiClient;
  final OfflineDatabase _offlineDb;

  Future<List<Asset>> fetchAllAssets(UserProfile user) async {
    List<Asset> sourceAssets;
    try {
      final decoded = await _apiClient.getJson('/asset');
      if (decoded is! List) {
        throw ApiException('The PPGS API returned invalid asset data.');
      }

      sourceAssets = decoded
          .whereType<Map<String, dynamic>>()
          .map(Asset.fromJson)
          .toList();

      // Supabase / Express backend is the authoritative source of truth.
      await _offlineDb.replaceCachedAssets(sourceAssets);
      await _offlineDb.setLastSyncedAt(DateTime.now().toUtc());
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      sourceAssets = await _offlineDb.getCachedAssets();
    }

    final pendingStatuses = await _loadPendingStatusOverrides(user.id);
    return sourceAssets
        .map((asset) {
          final pending = pendingStatuses[asset.id];
          return pending != null ? asset.copyWith(status: pending) : asset;
        })
        .where(
          (asset) => canViewAssetForUser(
            role: user.role,
            assignedRoomIds: user.roomIds,
            assetRoomId: asset.roomId,
          ),
        )
        .toList();
  }

  Future<Asset?> fetchAssetById(int id, UserProfile user) async {
    if (id <= 0) return null;
    Asset? asset;
    try {
      final decoded = await _apiClient.getJson('/asset/$id');
      if (decoded is! Map<String, dynamic>) return null;
      asset = Asset.fromJson(decoded);
      await _offlineDb.upsertCachedAsset(asset);
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 403) return null;
      if (!e.isNetworkError) rethrow;
      asset = await _offlineDb.getCachedAssetById(id);
    }

    if (asset == null) return null;
    if (!canViewAssetForUser(
      role: user.role,
      assignedRoomIds: user.roomIds,
      assetRoomId: asset.roomId,
    )) {
      return null;
    }

    final pendingStatuses = await _loadPendingStatusOverrides(user.id);
    final pending = pendingStatuses[asset.id];
    return pending != null ? asset.copyWith(status: pending) : asset;
  }

  /// Resolves an asset from a scanned QR code, deep link, URL, or raw tag/ID.
  Future<Asset?> fetchAssetByTagOrId(
    String scannedData,
    UserProfile user,
  ) async {
    final parsed = parseScannedQrData(scannedData);
    final allAssets = await fetchAllAssets(user);
    if (allAssets.isEmpty) return null;

    // 1. Exact match on explicit assetCode (?q=... / ?assetCode=...)
    if (parsed.assetCode != null && parsed.assetCode!.isNotEmpty) {
      final target = parsed.assetCode!.trim().toLowerCase();
      for (final asset in allAssets) {
        if ((asset.assetCode ?? '').trim().toLowerCase() == target) {
          return (await _tryEnrichAsset(asset, user));
        }
      }
    }

    // 2. Exact match on explicit assetId (&assetId=...)
    if (parsed.assetId != null && parsed.assetId! > 0) {
      for (final asset in allAssets) {
        if (asset.id == parsed.assetId) {
          return (await _tryEnrichAsset(asset, user));
        }
      }
    }

    // 3. Exact match across candidateCodes (asset_code, serial_number, or numeric id)
    for (final code in parsed.candidateCodes) {
      final clean = code.trim();
      if (clean.isEmpty) continue;
      final lower = clean.toLowerCase();

      for (final asset in allAssets) {
        if ((asset.assetCode ?? '').trim().toLowerCase() == lower) {
          return (await _tryEnrichAsset(asset, user));
        }
      }

      for (final asset in allAssets) {
        if ((asset.serialNumber ?? '').trim().toLowerCase() == lower) {
          return (await _tryEnrichAsset(asset, user));
        }
      }

      final numId = int.tryParse(clean);
      if (numId != null && numId > 0) {
        for (final asset in allAssets) {
          if (asset.id == numId) {
            return (await _tryEnrichAsset(asset, user));
          }
        }
      }
    }

    // 4. Fallback partial substring match
    for (final code in parsed.candidateCodes) {
      final query = code.trim().toLowerCase();
      if (query.isEmpty) continue;
      for (final asset in allAssets) {
        final searchable = [
          asset.name,
          asset.assetCode,
          asset.serialNumber,
          asset.brand,
          asset.location,
          asset.id.toString(),
        ];
        if (searchable.any((v) => (v ?? '').toLowerCase().contains(query))) {
          return (await _tryEnrichAsset(asset, user));
        }
      }
    }

    return null;
  }

  Future<Asset> _tryEnrichAsset(Asset fallback, UserProfile user) async {
    try {
      return (await fetchAssetById(fallback.id, user)) ?? fallback;
    } on ApiException catch (e) {
      if (e.isNetworkError) return fallback;
      rethrow;
    }
  }

  Future<RoomInventorySummary> fetchRoomInventory({
    required int roomId,
    String? fallbackRoomName,
    String? fallbackBuildingName,
    String? fallbackFloorName,
    required UserProfile user,
  }) async {
    final results = await Future.wait([
      fetchAllAssets(user),
      fetchRooms().catchError((_) => const <Room>[]),
    ]);

    final allAssets = results[0] as List<Asset>;
    final rooms = results[1] as List<Room>;

    final roomAssets =
        allAssets.where((asset) => asset.roomId == roomId).toList();

    Room? matchedRoom;
    for (final room in rooms) {
      if (room.id == roomId) {
        matchedRoom = room;
        break;
      }
    }

    final firstAsset = roomAssets.isNotEmpty ? roomAssets.first : null;
    final cleanFallbackRoom = fallbackRoomName?.trim();
    final cleanFallbackBuilding = fallbackBuildingName?.trim();
    final cleanFallbackFloor = fallbackFloorName?.trim();

    final roomName = (matchedRoom?.name.isNotEmpty == true
            ? matchedRoom!.name
            : null) ??
        firstAsset?.roomName ??
        (cleanFallbackRoom?.isNotEmpty == true ? cleanFallbackRoom : null) ??
        'Room #$roomId';

    final buildingName = (matchedRoom?.buildingName?.isNotEmpty == true
            ? matchedRoom!.buildingName
            : null) ??
        firstAsset?.buildingName ??
        (cleanFallbackBuilding?.isNotEmpty == true
            ? cleanFallbackBuilding
            : null) ??
        'Campus Building';

    final floorName = (matchedRoom?.floorName?.isNotEmpty == true
            ? matchedRoom!.floorName
            : null) ??
        firstAsset?.floorName ??
        (cleanFallbackFloor?.isNotEmpty == true ? cleanFallbackFloor : null) ??
        '—';

    return RoomInventorySummary.fromAssets(
      roomId: roomId,
      roomName: roomName,
      buildingName: buildingName,
      floorName: floorName,
      assets: roomAssets,
    );
  }

  /// Online-only status update: fetches authoritative record from Supabase/API,
  /// preserves all non-status fields, patches, and verifies persistence.
  Future<Asset> pushStatusUpdateOnline({
    required int assetId,
    required String newStatus,
    required UserProfile user,
  }) async {
    final normalizedStatus = normalizeAssetStatusKey(newStatus);
    if (!isValidAssetStatus(normalizedStatus)) {
      throw ApiException('Invalid asset status "$newStatus".');
    }

    final latestRaw = await _apiClient.getJson('/asset/$assetId');
    if (latestRaw is! Map<String, dynamic>) {
      throw ApiException('Asset not found.', statusCode: 404);
    }
    final latest = Asset.fromJson(latestRaw);

    if (!canEditAssetStatusForUser(
      role: user.role,
      assignedRoomIds: user.roomIds,
      assetRoomId: latest.roomId,
    )) {
      throw ApiException(
        'This account cannot update this asset status.',
        statusCode: 403,
      );
    }

    final payload = latest.toPreservingUpdatePayload(normalizedStatus);
    await _apiClient.patchJson('/asset/update/$assetId', body: payload);

    final verifiedRaw = await _apiClient.getJson('/asset/$assetId');
    if (verifiedRaw is! Map<String, dynamic>) {
      throw ApiException('Asset update could not be verified.');
    }
    final verified = Asset.fromJson(verifiedRaw);
    if (normalizeAssetStatusKey(verified.status) != normalizedStatus) {
      throw ApiException('Asset update could not be verified.');
    }
    await _offlineDb.upsertCachedAsset(verified);
    return verified;
  }

  /// Updates asset status online, or queues it in SQLite `sync_outbox` if offline.
  Future<({Asset asset, bool queuedOffline})> updateAssetStatus({
    required int assetId,
    required String newStatus,
    required UserProfile user,
  }) async {
    final normalizedStatus = normalizeAssetStatusKey(newStatus);
    if (!isValidAssetStatus(normalizedStatus)) {
      throw ApiException('Invalid asset status "$newStatus".');
    }

    try {
      final verified = await pushStatusUpdateOnline(
        assetId: assetId,
        newStatus: normalizedStatus,
        user: user,
      );
      return (asset: verified, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final cached = await _offlineDb.getCachedAssetById(assetId);
      if (cached == null) {
        throw ApiException(
          'Offline and asset #$assetId is not cached locally yet.',
          isNetworkError: true,
        );
      }
      if (!canEditAssetStatusForUser(
        role: user.role,
        assignedRoomIds: user.roomIds,
        assetRoomId: cached.roomId,
      )) {
        throw ApiException(
          'This account cannot update this asset status.',
          statusCode: 403,
        );
      }

      await _offlineDb.enqueueStatusUpdate(
        assetId: assetId,
        newStatus: normalizedStatus,
        userId: user.id,
      );
      await _offlineDb.updateCachedAssetStatus(assetId, normalizedStatus);
      return (
        asset: cached.copyWith(status: normalizedStatus),
        queuedOffline: true,
      );
    }
  }

  Future<List<String>> fetchCategories() async {
    try {
      final decoded = await _apiClient.getJson('/category');
      if (decoded is! List) return defaultAssetCategories;
      final names = <String>{};
      for (final row in decoded) {
        if (row is Map<String, dynamic>) {
          final name = (row['name'] ?? row['category_name'] ?? '')
              .toString()
              .trim();
          if (name.isNotEmpty) names.add(name);
        }
      }
      if (names.isEmpty) return defaultAssetCategories;
      final sorted = names.toList()..sort();
      await _offlineDb.replaceCachedCategories(sorted);
      return ['All', ...sorted];
    } catch (_) {
      final cached = await _offlineDb.getCachedCategories();
      if (cached.isNotEmpty) {
        return ['All', ...cached];
      }
      return defaultAssetCategories;
    }
  }

  Future<List<Room>> fetchRooms() async {
    try {
      final decoded = await _apiClient.getJson('/room');
      if (decoded is! List) {
        throw ApiException('The PPGS API returned invalid room data.');
      }
      final rooms = decoded
          .whereType<Map<String, dynamic>>()
          .map(Room.fromJson)
          .where((r) => r.id > 0 && r.name.isNotEmpty)
          .toList();
      await _offlineDb.replaceCachedRooms(rooms);
      return rooms;
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      return _offlineDb.getCachedRooms();
    }
  }

  Future<SyncStatus> fetchSyncStatus() async {
    try {
      final decoded = await _apiClient.getJson('/sync/status');
      if (decoded is Map<String, dynamic>) {
        return SyncStatus.fromJson(decoded);
      }
      return const SyncStatus(isOnline: true, mode: 'online');
    } catch (_) {
      return const SyncStatus(isOnline: false, mode: 'offline');
    }
  }

  Future<Map<int, String>> _loadPendingStatusOverrides(int userId) async {
    final items = await _offlineDb.getPendingOutboxItems(userId);
    final map = <int, String>{};
    for (final item in items) {
      if (item.operationType == OutboxOperationType.updateAssetStatus &&
          item.entityId != null) {
        final status = item.payload['status']?.toString();
        if (status != null && status.isNotEmpty) {
          map[item.entityId!] = status;
        }
      }
    }
    return map;
  }
}
