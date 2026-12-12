import 'dart:convert';
import 'dart:typed_data';

import '../models/asset.dart';
import '../models/infrastructure.dart';
import '../models/repair_request.dart';
import '../services/secure_storage_service.dart';
import 'offline_database_web.dart'
    if (dart.library.io) 'offline_database_io.dart';

class OutboxOperationType {
  OutboxOperationType._();

  static const String updateAssetStatus = 'update_asset_status';
  static const String submitRepairRequest = 'submit_repair_request';
}

class SyncOutboxItem {
  const SyncOutboxItem({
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

  factory SyncOutboxItem.fromRow(Map<String, Object?> row) {
    final rawPayload = (row['payload_json'] ?? '{}').toString();
    final decoded = jsonDecode(rawPayload);
    return SyncOutboxItem(
      id: (row['id'] as num).toInt(),
      operationType: (row['operation_type'] ?? '').toString(),
      entityId: (row['entity_id'] as num?)?.toInt(),
      payload: decoded is Map<String, dynamic>
          ? decoded
          : const <String, dynamic>{},
      attachmentBytes: row['attachment_bytes'] as Uint8List?,
      attachmentFilename: row['attachment_filename'] as String?,
      attachmentMime: row['attachment_mime'] as String?,
      createdByUserId: (row['created_by_user_id'] as num).toInt(),
      createdAt: (row['created_at'] ?? '').toString(),
      retryCount: (row['retry_count'] as num?)?.toInt() ?? 0,
      lastError: row['last_error'] as String?,
      status: (row['status'] ?? 'pending').toString(),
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
}

/// Platform-agnostic local mirror & offline mutation outbox.
/// Uses SQLite (`sqflite`) on native mobile/desktop and KeyValueStorage + memory on web.
abstract class OfflineDatabase {
  static Future<OfflineDatabase> open({
    Object? factory,
    String? dbPath,
    KeyValueStorage? webStorage,
  }) =>
      openPlatformOfflineDatabase(
        factory: factory,
        dbPath: dbPath,
        webStorage: webStorage,
      );

  Future<void> replaceCachedAssets(List<Asset> assets);
  Future<void> upsertCachedAsset(Asset asset);
  Future<List<Asset>> getCachedAssets();
  Future<Asset?> getCachedAssetById(int id);
  Future<void> updateCachedAssetStatus(int id, String newStatus);

  Future<void> replaceCachedRooms(List<Room> rooms);
  Future<List<Room>> getCachedRooms();

  Future<void> replaceCachedCategories(List<String> categories);
  Future<List<String>> getCachedCategories();

  Future<void> enqueueStatusUpdate({
    required int assetId,
    required String newStatus,
    required int userId,
  });

  Future<void> enqueueRepairRequest({
    required RepairRequestPayload payload,
    required int userId,
    RepairImageAttachment? image,
  });

  Future<List<SyncOutboxItem>> getPendingOutboxItems(int userId);
  Future<int> getPendingOutboxCount(int userId);
  Future<void> deleteOutboxItem(int id);
  Future<void> markOutboxRetry(int id, String error);
  Future<void> markOutboxPermanentFailure(int id, String error);

  Future<void> setLastSyncedAt(DateTime timestampUtc);
  Future<DateTime?> getLastSyncedAt();
  Future<void> clearEntityCaches();
  Future<void> close();
}
