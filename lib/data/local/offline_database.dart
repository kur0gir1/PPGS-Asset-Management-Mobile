import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/asset.dart';
import '../models/infrastructure.dart';
import '../models/repair_request.dart';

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

/// Local SQLite mirror & offline mutation outbox.
/// Supabase / Express backend remains the authoritative source of truth.
class OfflineDatabase {
  OfflineDatabase._(this._db);

  static const String _defaultDbName = 'ppgs_asset_offline.db';
  static const int _schemaVersion = 1;
  static const String _lastSyncedAtKey = 'last_synced_at';

  final Database _db;

  static Future<OfflineDatabase> open({
    DatabaseFactory? factory,
    String? dbPath,
  }) async {
    final effectiveFactory = factory ?? databaseFactory;
    final resolvedPath =
        dbPath ?? p.join(await effectiveFactory.getDatabasesPath(), _defaultDbName);

    final db = await effectiveFactory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        singleInstance: resolvedPath != inMemoryDatabasePath,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE cached_assets (
              id INTEGER PRIMARY KEY,
              asset_code TEXT,
              room_id INTEGER,
              category_name TEXT,
              status TEXT,
              payload_json TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_cached_assets_room_id ON cached_assets (room_id)',
          );
          await db.execute(
            'CREATE INDEX idx_cached_assets_code ON cached_assets (asset_code)',
          );
          await db.execute('''
            CREATE TABLE cached_rooms (
              id INTEGER PRIMARY KEY,
              name TEXT NOT NULL,
              floor_id INTEGER,
              floor_name TEXT,
              building_id INTEGER,
              building_name TEXT,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE cached_categories (
              name TEXT PRIMARY KEY,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE sync_outbox (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              operation_type TEXT NOT NULL,
              entity_id INTEGER,
              payload_json TEXT NOT NULL,
              attachment_bytes BLOB,
              attachment_filename TEXT,
              attachment_mime TEXT,
              created_by_user_id INTEGER NOT NULL,
              created_at TEXT NOT NULL,
              retry_count INTEGER NOT NULL DEFAULT 0,
              last_error TEXT,
              status TEXT NOT NULL DEFAULT 'pending'
            )
          ''');
          await db.execute('''
            CREATE TABLE sync_metadata (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
      ),
    );

    return OfflineDatabase._(db);
  }

  // ── Cached Assets ───────────────────────────────────────────────────────────

  Future<void> replaceCachedAssets(List<Asset> assets) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      await txn.delete('cached_assets');
      final batch = txn.batch();
      for (final asset in assets) {
        if (asset.id <= 0) continue;
        batch.insert(
          'cached_assets',
          {
            'id': asset.id,
            'asset_code': asset.assetCode,
            'room_id': asset.roomId,
            'category_name': asset.categoryName,
            'status': asset.status,
            'payload_json': jsonEncode(asset.toCacheJson()),
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertCachedAsset(Asset asset) async {
    if (asset.id <= 0) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.insert(
      'cached_assets',
      {
        'id': asset.id,
        'asset_code': asset.assetCode,
        'room_id': asset.roomId,
        'category_name': asset.categoryName,
        'status': asset.status,
        'payload_json': jsonEncode(asset.toCacheJson()),
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Asset>> getCachedAssets() async {
    final rows = await _db.query('cached_assets', orderBy: 'id DESC');
    final result = <Asset>[];
    for (final row in rows) {
      final raw = row['payload_json']?.toString();
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          result.add(Asset.fromJson(decoded));
        }
      } catch (_) {}
    }
    return result;
  }

  Future<Asset?> getCachedAssetById(int id) async {
    final rows = await _db.query(
      'cached_assets',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['payload_json']?.toString();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Asset.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<void> updateCachedAssetStatus(int id, String newStatus) async {
    final existing = await getCachedAssetById(id);
    if (existing == null) return;
    await upsertCachedAsset(existing.copyWith(status: newStatus));
  }

  // ── Cached Rooms ────────────────────────────────────────────────────────────

  Future<void> replaceCachedRooms(List<Room> rooms) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      await txn.delete('cached_rooms');
      final batch = txn.batch();
      for (final room in rooms) {
        if (room.id <= 0) continue;
        batch.insert(
          'cached_rooms',
          {
            'id': room.id,
            'name': room.name,
            'floor_id': room.floorId,
            'floor_name': room.floorName,
            'building_id': room.buildingId,
            'building_name': room.buildingName,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Room>> getCachedRooms() async {
    final rows = await _db.query('cached_rooms', orderBy: 'id ASC');
    return rows
        .map(
          (row) => Room(
            id: (row['id'] as num).toInt(),
            name: (row['name'] ?? '').toString(),
            floorId: (row['floor_id'] as num?)?.toInt(),
            floorName: row['floor_name'] as String?,
            buildingId: (row['building_id'] as num?)?.toInt(),
            buildingName: row['building_name'] as String?,
          ),
        )
        .toList();
  }

  // ── Cached Categories ───────────────────────────────────────────────────────

  Future<void> replaceCachedCategories(List<String> categories) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      await txn.delete('cached_categories');
      final batch = txn.batch();
      for (final name in categories) {
        if (name.trim().isEmpty || name.trim() == 'All') continue;
        batch.insert(
          'cached_categories',
          {'name': name.trim(), 'updated_at': now},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<String>> getCachedCategories() async {
    final rows = await _db.query('cached_categories', orderBy: 'name ASC');
    return rows
        .map((r) => (r['name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  // ── Sync Outbox ─────────────────────────────────────────────────────────────

  Future<void> enqueueStatusUpdate({
    required int assetId,
    required String newStatus,
    required int userId,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      // Coalesce pending offline status edits for the same asset + user.
      await txn.delete(
        'sync_outbox',
        where:
            'operation_type = ? AND entity_id = ? AND created_by_user_id = ? AND status = ?',
        whereArgs: [
          OutboxOperationType.updateAssetStatus,
          assetId,
          userId,
          'pending',
        ],
      );
      await txn.insert('sync_outbox', {
        'operation_type': OutboxOperationType.updateAssetStatus,
        'entity_id': assetId,
        'payload_json': jsonEncode({'status': newStatus}),
        'created_by_user_id': userId,
        'created_at': now,
        'retry_count': 0,
        'status': 'pending',
      });
    });
  }

  Future<void> enqueueRepairRequest({
    required RepairRequestPayload payload,
    required int userId,
    RepairImageAttachment? image,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.insert('sync_outbox', {
      'operation_type': OutboxOperationType.submitRepairRequest,
      'entity_id': payload.assetId,
      'payload_json': jsonEncode(payload.toJson()),
      'attachment_bytes': image?.bytes,
      'attachment_filename': image?.filename,
      'attachment_mime': image?.contentType,
      'created_by_user_id': userId,
      'created_at': now,
      'retry_count': 0,
      'status': 'pending',
    });
  }

  Future<List<SyncOutboxItem>> getPendingOutboxItems(int userId) async {
    final rows = await _db.query(
      'sync_outbox',
      where: 'created_by_user_id = ? AND status = ?',
      whereArgs: [userId, 'pending'],
      orderBy: 'id ASC',
    );
    return rows.map(SyncOutboxItem.fromRow).toList();
  }

  Future<int> getPendingOutboxCount(int userId) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM sync_outbox WHERE created_by_user_id = ? AND status = ?',
      [userId, 'pending'],
    );
    return (rows.first['cnt'] as num?)?.toInt() ?? 0;
  }

  Future<void> deleteOutboxItem(int id) async {
    await _db.delete('sync_outbox', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markOutboxRetry(int id, String error) async {
    await _db.rawUpdate(
      'UPDATE sync_outbox SET retry_count = retry_count + 1, last_error = ? WHERE id = ?',
      [error, id],
    );
  }

  Future<void> markOutboxPermanentFailure(int id, String error) async {
    await _db.update(
      'sync_outbox',
      {'status': 'failed', 'last_error': error},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ── Metadata & Cleanup ──────────────────────────────────────────────────────

  Future<void> setLastSyncedAt(DateTime timestampUtc) async {
    await _db.insert(
      'sync_metadata',
      {
        'key': _lastSyncedAtKey,
        'value': timestampUtc.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DateTime?> getLastSyncedAt() async {
    final rows = await _db.query(
      'sync_metadata',
      where: 'key = ?',
      whereArgs: [_lastSyncedAtKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DateTime.tryParse(rows.first['value']?.toString() ?? '');
  }

  /// Clears cached entity snapshots on logout so data never leaks across users.
  Future<void> clearEntityCaches() async {
    await _db.transaction((txn) async {
      await txn.delete('cached_assets');
      await txn.delete('cached_rooms');
      await txn.delete('cached_categories');
      await txn.delete('sync_metadata');
    });
  }

  Future<void> close() => _db.close();
}
