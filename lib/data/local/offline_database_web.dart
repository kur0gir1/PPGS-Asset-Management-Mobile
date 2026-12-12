import 'dart:convert';
import 'dart:typed_data';

import '../models/asset.dart';
import '../models/infrastructure.dart';
import '../models/repair_request.dart';
import '../services/secure_storage_service.dart';
import 'offline_database.dart';

Future<OfflineDatabase> openPlatformOfflineDatabase({
  Object? factory,
  String? dbPath,
  KeyValueStorage? webStorage,
}) =>
    WebOfflineDatabase.open(storage: webStorage);

/// Web/PWA offline cache & outbox backed by in-memory state + KeyValueStorage.
class WebOfflineDatabase implements OfflineDatabase {
  WebOfflineDatabase._(this._storage);

  static const String _assetsKey = 'web_cached_assets';
  static const String _roomsKey = 'web_cached_rooms';
  static const String _categoriesKey = 'web_cached_categories';
  static const String _outboxKey = 'web_sync_outbox';
  static const String _lastSyncedKey = 'web_last_synced_at';

  final KeyValueStorage? _storage;
  final Map<int, Asset> _assets = <int, Asset>{};
  List<Room> _rooms = <Room>[];
  List<String> _categories = <String>[];
  final List<_WebOutboxEntry> _outbox = <_WebOutboxEntry>[];
  DateTime? _lastSyncedAt;
  int _nextOutboxId = 1;

  static Future<WebOfflineDatabase> open({KeyValueStorage? storage}) async {
    final db = WebOfflineDatabase._(storage);
    await db._hydrate();
    return db;
  }

  Future<void> _hydrate() async {
    if (_storage == null) return;
    try {
      final rawAssets = await _storage.read(_assetsKey);
      if (rawAssets != null && rawAssets.isNotEmpty) {
        final decoded = jsonDecode(rawAssets);
        if (decoded is List) {
          for (final item in decoded.whereType<Map<String, dynamic>>()) {
            final asset = Asset.fromJson(item);
            if (asset.id > 0) _assets[asset.id] = asset;
          }
        }
      }
    } catch (_) {}

    try {
      final rawRooms = await _storage.read(_roomsKey);
      if (rawRooms != null && rawRooms.isNotEmpty) {
        final decoded = jsonDecode(rawRooms);
        if (decoded is List) {
          _rooms = decoded
              .whereType<Map<String, dynamic>>()
              .map(Room.fromJson)
              .where((r) => r.id > 0 && r.name.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}

    try {
      final rawCats = await _storage.read(_categoriesKey);
      if (rawCats != null && rawCats.isNotEmpty) {
        final decoded = jsonDecode(rawCats);
        if (decoded is List) {
          _categories = decoded.map((e) => e.toString()).toList();
        }
      }
    } catch (_) {}

    try {
      final rawOutbox = await _storage.read(_outboxKey);
      if (rawOutbox != null && rawOutbox.isNotEmpty) {
        final decoded = jsonDecode(rawOutbox);
        if (decoded is List) {
          for (final row in decoded.whereType<Map<String, dynamic>>()) {
            final entry = _WebOutboxEntry.fromJson(row);
            _outbox.add(entry);
            if (entry.id >= _nextOutboxId) {
              _nextOutboxId = entry.id + 1;
            }
          }
        }
      }
    } catch (_) {}

    try {
      final rawLast = await _storage.read(_lastSyncedKey);
      if (rawLast != null && rawLast.isNotEmpty) {
        _lastSyncedAt = DateTime.tryParse(rawLast);
      }
    } catch (_) {}
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _storage?.write(key, value);
    } catch (_) {
      // Ignore browser storage quota errors while preserving in-memory cache.
    }
  }

  Future<void> _safeDelete(String key) async {
    try {
      await _storage?.delete(key);
    } catch (_) {}
  }

  @override
  Future<void> replaceCachedAssets(List<Asset> assets) async {
    _assets.clear();
    for (final a in assets) {
      if (a.id > 0) _assets[a.id] = a;
    }
    await _safeWrite(
      _assetsKey,
      jsonEncode(_assets.values.map((a) => a.toCacheJson()).toList()),
    );
  }

  @override
  Future<void> upsertCachedAsset(Asset asset) async {
    if (asset.id <= 0) return;
    _assets[asset.id] = asset;
    await _safeWrite(
      _assetsKey,
      jsonEncode(_assets.values.map((a) => a.toCacheJson()).toList()),
    );
  }

  @override
  Future<List<Asset>> getCachedAssets() async {
    final list = _assets.values.toList()..sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  @override
  Future<Asset?> getCachedAssetById(int id) async => _assets[id];

  @override
  Future<void> updateCachedAssetStatus(int id, String newStatus) async {
    final existing = _assets[id];
    if (existing == null) return;
    await upsertCachedAsset(existing.copyWith(status: newStatus));
  }

  @override
  Future<void> replaceCachedRooms(List<Room> rooms) async {
    _rooms = rooms.where((r) => r.id > 0 && r.name.isNotEmpty).toList();
    await _safeWrite(
      _roomsKey,
      jsonEncode(
        _rooms
            .map(
              (r) => {
                'id': r.id,
                'name': r.name,
                'floor_id': r.floorId,
                'floor_name': r.floorName,
                'building_id': r.buildingId,
                'building_name': r.buildingName,
              },
            )
            .toList(),
      ),
    );
  }

  @override
  Future<List<Room>> getCachedRooms() async => List<Room>.unmodifiable(_rooms);

  @override
  Future<void> replaceCachedCategories(List<String> categories) async {
    _categories = categories
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty && c != 'All')
        .toList()
      ..sort();
    await _safeWrite(_categoriesKey, jsonEncode(_categories));
  }

  @override
  Future<List<String>> getCachedCategories() async =>
      List<String>.unmodifiable(_categories);

  Future<void> _persistOutbox() async {
    await _safeWrite(
      _outboxKey,
      jsonEncode(_outbox.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<void> enqueueStatusUpdate({
    required int assetId,
    required String newStatus,
    required int userId,
  }) async {
    _outbox.removeWhere(
      (item) =>
          item.operationType == OutboxOperationType.updateAssetStatus &&
          item.entityId == assetId &&
          item.createdByUserId == userId &&
          item.status == 'pending',
    );
    _outbox.add(
      _WebOutboxEntry(
        id: _nextOutboxId++,
        operationType: OutboxOperationType.updateAssetStatus,
        entityId: assetId,
        payload: {'status': newStatus},
        createdByUserId: userId,
        createdAt: DateTime.now().toUtc().toIso8601String(),
        retryCount: 0,
        status: 'pending',
      ),
    );
    await _persistOutbox();
  }

  @override
  Future<void> enqueueRepairRequest({
    required RepairRequestPayload payload,
    required int userId,
    RepairImageAttachment? image,
  }) async {
    _outbox.add(
      _WebOutboxEntry(
        id: _nextOutboxId++,
        operationType: OutboxOperationType.submitRepairRequest,
        entityId: payload.assetId,
        payload: payload.toJson(),
        attachmentBytes: image?.bytes,
        attachmentFilename: image?.filename,
        attachmentMime: image?.contentType,
        createdByUserId: userId,
        createdAt: DateTime.now().toUtc().toIso8601String(),
        retryCount: 0,
        status: 'pending',
      ),
    );
    await _persistOutbox();
  }

  @override
  Future<List<SyncOutboxItem>> getPendingOutboxItems(int userId) async {
    return _outbox
        .where((e) => e.createdByUserId == userId && e.status == 'pending')
        .map((e) => e.toSyncOutboxItem())
        .toList();
  }

  @override
  Future<int> getPendingOutboxCount(int userId) async {
    return _outbox
        .where((e) => e.createdByUserId == userId && e.status == 'pending')
        .length;
  }

  @override
  Future<void> deleteOutboxItem(int id) async {
    _outbox.removeWhere((e) => e.id == id);
    await _persistOutbox();
  }

  @override
  Future<void> markOutboxRetry(int id, String error) async {
    final idx = _outbox.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    _outbox[idx] = _outbox[idx].copyWith(
      retryCount: _outbox[idx].retryCount + 1,
      lastError: error,
    );
    await _persistOutbox();
  }

  @override
  Future<void> markOutboxPermanentFailure(int id, String error) async {
    final idx = _outbox.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    _outbox[idx] = _outbox[idx].copyWith(status: 'failed', lastError: error);
    await _persistOutbox();
  }

  @override
  Future<void> setLastSyncedAt(DateTime timestampUtc) async {
    _lastSyncedAt = timestampUtc.toUtc();
    await _safeWrite(_lastSyncedKey, _lastSyncedAt!.toIso8601String());
  }

  @override
  Future<DateTime?> getLastSyncedAt() async => _lastSyncedAt;

  @override
  Future<void> clearEntityCaches() async {
    _assets.clear();
    _rooms = <Room>[];
    _categories = <String>[];
    _lastSyncedAt = null;
    await _safeDelete(_assetsKey);
    await _safeDelete(_roomsKey);
    await _safeDelete(_categoriesKey);
    await _safeDelete(_lastSyncedKey);
  }

  @override
  Future<void> close() async {}
}

class _WebOutboxEntry {
  const _WebOutboxEntry({
    required this.id,
    required this.operationType,
    this.entityId,
    required this.payload,
    this.attachmentBytes,
    this.attachmentFilename,
    this.attachmentMime,
    required this.createdByUserId,
    required this.createdAt,
    required this.retryCount,
    this.lastError,
    required this.status,
  });

  factory _WebOutboxEntry.fromJson(Map<String, dynamic> json) {
    final rawBytes = json['attachment_bytes']?.toString();
    return _WebOutboxEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      operationType: (json['operation_type'] ?? '').toString(),
      entityId: (json['entity_id'] as num?)?.toInt(),
      payload: json['payload'] is Map<String, dynamic>
          ? json['payload'] as Map<String, dynamic>
          : const <String, dynamic>{},
      attachmentBytes:
          rawBytes != null && rawBytes.isNotEmpty ? base64Decode(rawBytes) : null,
      attachmentFilename: json['attachment_filename'] as String?,
      attachmentMime: json['attachment_mime'] as String?,
      createdByUserId: (json['created_by_user_id'] as num?)?.toInt() ?? 0,
      createdAt: (json['created_at'] ?? '').toString(),
      retryCount: (json['retry_count'] as num?)?.toInt() ?? 0,
      lastError: json['last_error'] as String?,
      status: (json['status'] ?? 'pending').toString(),
    );
  }

  final int id;
  final String operationType;
  final int? entityId;
  final Map<String, dynamic> payload;
  final Uint8List? attachmentBytes;
  final String? attachmentFilename;
  final String? attachmentMime;
  final int createdByUserId;
  final String createdAt;
  final int retryCount;
  final String? lastError;
  final String status;

  _WebOutboxEntry copyWith({
    int? retryCount,
    String? lastError,
    String? status,
  }) {
    return _WebOutboxEntry(
      id: id,
      operationType: operationType,
      entityId: entityId,
      payload: payload,
      attachmentBytes: attachmentBytes,
      attachmentFilename: attachmentFilename,
      attachmentMime: attachmentMime,
      createdByUserId: createdByUserId,
      createdAt: createdAt,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'operation_type': operationType,
        'entity_id': entityId,
        'payload': payload,
        if (attachmentBytes != null)
          'attachment_bytes': base64Encode(attachmentBytes!),
        'attachment_filename': attachmentFilename,
        'attachment_mime': attachmentMime,
        'created_by_user_id': createdByUserId,
        'created_at': createdAt,
        'retry_count': retryCount,
        'last_error': lastError,
        'status': status,
      };

  SyncOutboxItem toSyncOutboxItem() => SyncOutboxItem(
        id: id,
        operationType: operationType,
        entityId: entityId,
        payload: payload,
        attachmentBytes: attachmentBytes,
        attachmentFilename: attachmentFilename,
        attachmentMime: attachmentMime,
        createdByUserId: createdByUserId,
        createdAt: createdAt,
        retryCount: retryCount,
        lastError: lastError,
        status: status,
      );
}
