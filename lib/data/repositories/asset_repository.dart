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
    if (!canAccessInventoryRole(user.role)) {
      return const <Asset>[];
    }
    if (isRoomScopedRole(user.role) && user.roomIds.isEmpty) {
      await _offlineDb.clearEntityCaches();
      return const <Asset>[];
    }

    List<Asset> allowedAssets;
    try {
      final queryParameters = isRoomScopedRole(user.role)
          ? <String, String>{'roomIds': user.roomIds.join(',')}
          : null;
      final decoded = await _apiClient.getJson(
        '/asset',
        queryParameters: queryParameters,
      );
      if (decoded is! List) {
        throw ApiException('The PPGS API returned invalid asset data.');
      }

      // Filter by role & room scope BEFORE persisting to local offline cache.
      allowedAssets = decoded
          .whereType<Map<String, dynamic>>()
          .map(Asset.fromJson)
          .where(
            (asset) => canViewAssetForUser(
              role: user.role,
              assignedRoomIds: user.roomIds,
              assetRoomId: asset.roomId,
            ),
          )
          .toList();

      await _offlineDb.replaceCachedAssets(allowedAssets);
      await _offlineDb.setLastSyncedAt(DateTime.now().toUtc());
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      final cached = await _offlineDb.getCachedAssets();
      allowedAssets = cached
          .where(
            (asset) => canViewAssetForUser(
              role: user.role,
              assignedRoomIds: user.roomIds,
              assetRoomId: asset.roomId,
            ),
          )
          .toList();
    }

    final pendingStatuses = await _loadPendingStatusOverrides(user.id);
    return allowedAssets.map((asset) {
      final pending = pendingStatuses[asset.id];
      return pending != null ? asset.copyWith(status: pending) : asset;
    }).toList();
  }

  Future<Asset?> fetchAssetById(int id, UserProfile user) async {
    if (id <= 0 || !canAccessInventoryRole(user.role)) return null;
    if (isRoomScopedRole(user.role) && user.roomIds.isEmpty) return null;

    Asset? asset;
    try {
      final decoded = await _apiClient.getJson('/asset/$id');
      if (decoded is! Map<String, dynamic>) return null;
      final candidate = Asset.fromJson(decoded);
      if (!canViewAssetForUser(
        role: user.role,
        assignedRoomIds: user.roomIds,
        assetRoomId: candidate.roomId,
      )) {
        return null;
      }
      asset = candidate;
      await _offlineDb.upsertCachedAsset(asset);
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 403) return null;
      if (!e.isNetworkError) rethrow;
      final cached = await _offlineDb.getCachedAssetById(id);
      if (cached != null &&
          canViewAssetForUser(
            role: user.role,
            assignedRoomIds: user.roomIds,
            assetRoomId: cached.roomId,
          )) {
        asset = cached;
      }
    }

    if (asset == null) return null;
    final pendingStatuses = await _loadPendingStatusOverrides(user.id);
    final pending = pendingStatuses[asset.id];
    return pending != null ? asset.copyWith(status: pending) : asset;
  }

  /// Resolves an asset from a scanned QR code, deep link, URL, or raw tag/ID.
  Future<Asset?> fetchAssetByTagOrId(
    String scannedData,
    UserProfile user,
  ) async {
    if (!canAccessInventoryRole(user.role)) return null;

    final parsed = parseScannedQrData(scannedData);

    // Fast path when explicit numeric assetId is present (e.g. ?assetId=42).
    if (parsed.assetId != null && parsed.assetId! > 0) {
      final direct = await fetchAssetById(parsed.assetId!, user);
      if (direct != null) {
        if (parsed.assetCode == null ||
            parsed.assetCode!.trim().isEmpty ||
            _compact(direct.assetCode) == _compact(parsed.assetCode)) {
          return direct;
        }
      }
    }

    final allAssets = await fetchAllAssets(user);
    if (allAssets.isEmpty) return null;

    // 1. Exact match on explicit assetCode (?q=... / ?assetCode=...)
    if (parsed.assetCode != null && parsed.assetCode!.isNotEmpty) {
      final target = parsed.assetCode!.trim().toLowerCase();
      final targetCompact = _compact(target);
      for (final asset in allAssets) {
        final code = (asset.assetCode ?? '').trim().toLowerCase();
        if (code == target ||
            (targetCompact.isNotEmpty && _compact(code) == targetCompact)) {
          return _tryEnrichAsset(asset, user);
        }
      }
    }

    // 2. Exact match on explicit assetId (&assetId=...)
    if (parsed.assetId != null && parsed.assetId! > 0) {
      for (final asset in allAssets) {
        if (asset.id == parsed.assetId) {
          return _tryEnrichAsset(asset, user);
        }
      }
    }

    // 3. Exact match across candidateCodes (asset_code, serial_number, or numeric id)
    for (final code in parsed.candidateCodes) {
      final clean = code.trim();
      if (clean.isEmpty) continue;
      final lower = clean.toLowerCase();
      final compact = _compact(lower);

      for (final asset in allAssets) {
        final aCode = (asset.assetCode ?? '').trim().toLowerCase();
        if (aCode == lower ||
            (compact.isNotEmpty && _compact(aCode) == compact)) {
          return _tryEnrichAsset(asset, user);
        }
      }

      for (final asset in allAssets) {
        final serial = (asset.serialNumber ?? '').trim().toLowerCase();
        if (serial == lower ||
            (compact.isNotEmpty && _compact(serial) == compact)) {
          return _tryEnrichAsset(asset, user);
        }
      }

      final numId = int.tryParse(clean);
      if (numId != null && numId > 0) {
        for (final asset in allAssets) {
          if (asset.id == numId) {
            return _tryEnrichAsset(asset, user);
          }
        }
      }
    }

    // 4. Multi-token partial substring match
    for (final code in parsed.candidateCodes) {
      final tokens = code
          .trim()
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      if (tokens.isEmpty) continue;

      for (final asset in allAssets) {
        final corpus = [
          asset.name,
          asset.assetCode,
          asset.serialNumber,
          asset.brand,
          asset.location,
          asset.roomName,
          asset.id.toString(),
        ].whereType<String>().join(' ').toLowerCase();
        final compactCorpus = _compact(corpus);

        final allTokensMatch = tokens.every((token) {
          final compactToken = _compact(token);
          return corpus.contains(token) ||
              (compactToken.isNotEmpty && compactCorpus.contains(compactToken));
        });
        if (allTokensMatch) {
          return _tryEnrichAsset(asset, user);
        }
      }
    }

    return null;
  }

  /// Resolves a single asset for repair reporting.
  /// Teachers can resolve a single asset by exact QR/code without browsing
  /// inventory, and receive a redacted model stripping financial/spec data.
  Future<Asset?> lookupSingleAssetForRepair(
    String rawInput,
    UserProfile user,
  ) async {
    if (!canSubmitRepairRequestRole(user.role)) return null;

    if (canAccessInventoryRole(user.role)) {
      return fetchAssetByTagOrId(rawInput, user);
    }

    // Teacher single-asset lookup path: never writes to cached_assets.
    final parsed = parseScannedQrData(rawInput);
    Asset? matched;

    if (parsed.assetId != null && parsed.assetId! > 0) {
      try {
        final decoded = await _apiClient.getJson('/asset/${parsed.assetId}');
        if (decoded is Map<String, dynamic>) {
          matched = Asset.fromJson(decoded);
        }
      } on ApiException catch (e) {
        if (e.statusCode != 404 && e.statusCode != 403 && !e.isNetworkError) {
          rethrow;
        }
      }
    }

    if (matched == null) {
      final queryTerm = (parsed.assetCode?.trim().isNotEmpty == true
              ? parsed.assetCode!
              : (parsed.candidateCodes.isNotEmpty
                  ? parsed.candidateCodes.first
                  : rawInput.trim()))
          .trim();
      if (queryTerm.isEmpty) return null;

      try {
        final decoded = await _apiClient.getJson(
          '/asset',
          queryParameters: {'q': queryTerm},
        );
        if (decoded is List) {
          final candidates = decoded
              .whereType<Map<String, dynamic>>()
              .map(Asset.fromJson)
              .toList();
          matched = _findExactAssetMatch(candidates, parsed);
        }
      } on ApiException catch (e) {
        if (e.statusCode != 404 && e.statusCode != 403 && !e.isNetworkError) {
          rethrow;
        }
      }
    }

    if (matched == null) return null;
    if (!canLookupAssetForRepair(
      role: user.role,
      assignedRoomIds: user.roomIds,
      assetRoomId: matched.roomId,
    )) {
      return null;
    }

    // Redact financial, warranty, supplier, and specification details for teachers.
    return Asset(
      id: matched.id,
      assetCode: matched.assetCode,
      name: matched.name,
      brand: matched.brand,
      roomId: matched.roomId,
      roomName: matched.roomName,
      floorName: matched.floorName,
      buildingName: matched.buildingName,
      location: matched.location,
    );
  }

  Asset? _findExactAssetMatch(List<Asset> candidates, ParsedQrData parsed) {
    if (parsed.assetCode != null && parsed.assetCode!.isNotEmpty) {
      final target = parsed.assetCode!.trim().toLowerCase();
      final targetCompact = _compact(target);
      for (final asset in candidates) {
        final code = (asset.assetCode ?? '').trim().toLowerCase();
        if (code == target ||
            (targetCompact.isNotEmpty && _compact(code) == targetCompact)) {
          return asset;
        }
      }
    }

    for (final code in parsed.candidateCodes) {
      final lower = code.trim().toLowerCase();
      final compact = _compact(lower);
      for (final asset in candidates) {
        final aCode = (asset.assetCode ?? '').trim().toLowerCase();
        final serial = (asset.serialNumber ?? '').trim().toLowerCase();
        if (aCode == lower ||
            serial == lower ||
            asset.id.toString() == lower ||
            (compact.isNotEmpty &&
                (_compact(aCode) == compact || _compact(serial) == compact))) {
          return asset;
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
    if (!canViewRoomForUser(
      role: user.role,
      assignedRoomIds: user.roomIds,
      roomId: roomId,
    )) {
      throw ApiException(
        'Access denied. This room is outside your assigned location.',
        statusCode: 403,
      );
    }

    final results = await Future.wait([
      fetchAllAssets(user),
      fetchRooms(user).catchError((_) => const <Room>[]),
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

  /// Updates asset status online, or queues it in local `sync_outbox` if offline.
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

  Future<List<String>> fetchCategories(
    UserProfile user, {
    List<Asset>? scopedAssets,
  }) async {
    if (!canAccessInventoryRole(user.role)) {
      return const ['All'];
    }

    if (isRoomScopedRole(user.role)) {
      final assets = scopedAssets ?? await fetchAllAssets(user);
      final names = assets
          .map((a) => (a.categoryName ?? '').trim())
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      return ['All', ...names];
    }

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

  Future<List<Room>> fetchRooms(
    UserProfile user, {
    bool forRepair = false,
  }) async {
    bool allowRoom(int roomId) => forRepair
        ? canSelectRepairRoomForUser(
            role: user.role,
            assignedRoomIds: user.roomIds,
            roomId: roomId,
          )
        : canViewRoomForUser(
            role: user.role,
            assignedRoomIds: user.roomIds,
            roomId: roomId,
          );

    if (isRoomScopedRole(user.role) && user.roomIds.isEmpty) {
      return const <Room>[];
    }

    try {
      final decoded = await _apiClient.getJson('/room');
      if (decoded is! List) {
        throw ApiException('The PPGS API returned invalid room data.');
      }
      final rooms = decoded
          .whereType<Map<String, dynamic>>()
          .map(Room.fromJson)
          .where((r) => r.id > 0 && r.name.isNotEmpty && allowRoom(r.id))
          .toList();
      if (!isTeacherRole(user.role)) {
        await _offlineDb.replaceCachedRooms(rooms);
      }
      return rooms;
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      final cached = await _offlineDb.getCachedRooms();
      return cached.where((r) => allowRoom(r.id)).toList();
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

  static String _compact(String? value) =>
      (value ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
