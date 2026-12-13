class AssetSpecification {
  const AssetSpecification({
    required this.name,
    required this.value,
  });

  final String name;
  final String value;

  Map<String, dynamic> toJson() => {
        'spec_name': name,
        'spec_value': value,
      };
}

class AssetMovementRecord {
  const AssetMovementRecord({
    this.fromLocation,
    this.toLocation,
    this.movementType,
    this.date,
    this.notes,
    this.performedBy,
  });

  factory AssetMovementRecord.fromJson(Map<String, dynamic> json) {
    final fromRoom = Asset._nonEmpty(json['from_room_name']) ??
        Asset._nonEmpty(json['previous_room_name']) ??
        Asset._nonEmpty(json['from_room']);
    final fromBuilding = Asset._nonEmpty(json['from_building_name']) ??
        Asset._nonEmpty(json['previous_building_name']);
    final formattedFrom = fromRoom != null
        ? (fromBuilding != null ? '$fromRoom ($fromBuilding)' : fromRoom)
        : null;

    final toRoom = Asset._nonEmpty(json['to_room_name']) ??
        Asset._nonEmpty(json['current_room_name']) ??
        Asset._nonEmpty(json['to_room']);
    final toBuilding = Asset._nonEmpty(json['to_building_name']) ??
        Asset._nonEmpty(json['current_building_name']);
    final formattedTo = toRoom != null
        ? (toBuilding != null ? '$toRoom ($toBuilding)' : toRoom)
        : null;

    return AssetMovementRecord(
      fromLocation: Asset._nonEmpty(json['from_location']) ?? formattedFrom,
      toLocation: Asset._nonEmpty(json['to_location']) ?? formattedTo,
      movementType: Asset._nonEmpty(json['movement_type']) ??
          Asset._nonEmpty(json['action']) ??
          Asset._nonEmpty(json['action_type']) ??
          Asset._nonEmpty(json['type']),
      date: Asset._nonEmpty(json['moved_at']) ??
          Asset._nonEmpty(json['history_date']) ??
          Asset._nonEmpty(json['movement_date']) ??
          Asset._nonEmpty(json['date']) ??
          Asset._nonEmpty(json['created_at']) ??
          Asset._nonEmpty(json['timestamp']),
      notes: Asset._nonEmpty(json['notes']) ??
          Asset._nonEmpty(json['remarks']) ??
          Asset._nonEmpty(json['reason']),
      performedBy: Asset._nonEmpty(json['moved_by_name']) ??
          Asset._nonEmpty(json['performed_by_name']) ??
          Asset._nonEmpty(json['performed_by']) ??
          Asset._nonEmpty(json['user_name']) ??
          Asset._nonEmpty(json['handled_by']),
    );
  }

  final String? fromLocation;
  final String? toLocation;
  final String? movementType;
  final String? date;
  final String? notes;
  final String? performedBy;

  Map<String, dynamic> toJson() => {
        'from_location': fromLocation,
        'to_location': toLocation,
        'movement_type': movementType,
        'date': date,
        'notes': notes,
        'performed_by': performedBy,
      };
}

class Asset {
  const Asset({
    required this.id,
    this.assetDetailsId,
    this.assetCode,
    this.name,
    this.subcategory,
    this.brand,
    this.model,
    this.serialNumber,
    this.condition,
    this.description,
    this.price,
    this.quantity,
    this.status,
    this.categoryId,
    this.categoryName,
    this.roomId,
    this.roomName,
    this.roomCode,
    this.floorId,
    this.floorName,
    this.buildingId,
    this.buildingName,
    this.buildingShortcut,
    this.supplierId,
    this.supplierName,
    this.datePurchased,
    this.dateDelivered,
    this.warrantyMonths,
    this.warrantyEndDate,
    this.warrantyProvider,
    this.assetImage,
    this.encodedByName,
    this.createdAt,
    this.specifications = const [],
    this.movementHistory = const [],
    this.cumulativeRepairCost = 0,
    this.exceedsReplacementThreshold = false,
    this.location,
  });

  factory Asset.fromJson(Map<String, dynamic> json) {
    final currentRoom = json['current_room'] is Map<String, dynamic>
        ? json['current_room'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final buildingName = _nonEmpty(json['building_name']) ??
        _nonEmpty(currentRoom['building_name']);
    final buildingShortcut = _nonEmpty(json['building_shortcut']) ??
        _nonEmpty(currentRoom['building_shortcut']);
    final floorName = _nonEmpty(json['floor_name']) ??
        _nonEmpty(currentRoom['floor_name']) ??
        _nonEmpty(currentRoom['floor_number']);
    final roomName = _nonEmpty(json['room_name']) ??
        _nonEmpty(currentRoom['room_name']) ??
        _nonEmpty(currentRoom['name']);
    final roomCode =
        _nonEmpty(json['room_code']) ?? _nonEmpty(currentRoom['room_code']);

    final computedLocation = _nonEmpty(json['location']) ??
        [
          buildingName,
          if (floorName != null) 'Flr $floorName',
          roomName,
        ].whereType<String>().join(' - ');

    final categoryNested = json['category'] is Map<String, dynamic>
        ? json['category'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final supplierNested = json['supplier'] is Map<String, dynamic>
        ? json['supplier'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return Asset(
      id: _toInt(json['id']) ?? 0,
      assetDetailsId: _toInt(json['asset_details_id']),
      assetCode: _nonEmpty(json['asset_code']),
      name: _nonEmpty(json['name']) ?? _nonEmpty(json['asset_code']),
      subcategory: _nonEmpty(json['subcategory']),
      brand: _nonEmpty(json['brand']),
      model: _nonEmpty(json['model']) ?? _nonEmpty(json['model_number']),
      serialNumber: _nonEmpty(json['serial_number']),
      condition:
          _nonEmpty(json['condition']) ?? _nonEmpty(json['asset_condition']),
      description: _nonEmpty(json['description']),
      price: _toDouble(json['price']),
      quantity: _toInt(json['quantity']),
      status: _nonEmpty(json['status']) ?? 'in_use',
      categoryId: _toInt(json['category_id']),
      categoryName: _nonEmpty(json['category_name']) ??
          _nonEmpty(categoryNested['category_name']) ??
          _nonEmpty(categoryNested['name']),
      roomId: _toInt(json['room_id']) ?? _toInt(currentRoom['id']),
      roomName: roomName,
      roomCode: roomCode,
      floorId: _toInt(json['floor_id']),
      floorName: floorName,
      buildingId: _toInt(json['building_id']),
      buildingName: buildingName,
      buildingShortcut: buildingShortcut,
      supplierId: _toInt(json['supplier_id']),
      supplierName:
          _nonEmpty(json['supplier_name']) ?? _nonEmpty(supplierNested['name']),
      datePurchased: _nonEmpty(json['date_purchased']),
      dateDelivered: _nonEmpty(json['date_delivered']),
      warrantyMonths: _toInt(json['warranty_months']),
      warrantyEndDate: _nonEmpty(json['warranty_end_date']),
      warrantyProvider: _nonEmpty(json['warranty_provider']),
      assetImage: _nonEmpty(json['asset_image']),
      encodedByName: _nonEmpty(json['encoded_by_name']) ??
          _nonEmpty(json['created_by_name']) ??
          _nonEmpty(json['encoded_by']) ??
          _joinNonEmpty([
            _nonEmpty(json['encoded_by_first_name']),
            _nonEmpty(json['encoded_by_last_name']),
          ]),
      createdAt: _nonEmpty(json['created_at']) ??
          _nonEmpty(json['asset_created_at']) ??
          _nonEmpty(json['details_created_at']) ??
          _nonEmpty(json['date_encoded']),
      specifications: _parseSpecs(json['specifications']),
      movementHistory:
          _parseMovements(json['movement_history'] ?? json['history']),
      cumulativeRepairCost: _toDouble(json['cumulative_repair_cost']) ?? 0,
      exceedsReplacementThreshold:
          json['exceeds_replacement_threshold'] == true ||
              json['exceeds_replacement_threshold'] == 1,
      location: computedLocation.isEmpty ? null : computedLocation,
    );
  }

  final int id;
  final int? assetDetailsId;
  final String? assetCode;
  final String? name;
  final String? subcategory;
  final String? brand;
  final String? model;
  final String? serialNumber;
  final String? condition;
  final String? description;
  final double? price;
  final int? quantity;
  final String? status;
  final int? categoryId;
  final String? categoryName;
  final int? roomId;
  final String? roomName;
  final String? roomCode;
  final int? floorId;
  final String? floorName;
  final int? buildingId;
  final String? buildingName;
  final String? buildingShortcut;
  final int? supplierId;
  final String? supplierName;
  final String? datePurchased;
  final String? dateDelivered;
  final int? warrantyMonths;
  final String? warrantyEndDate;
  final String? warrantyProvider;
  final String? assetImage;
  final String? encodedByName;
  final String? createdAt;
  final List<AssetSpecification> specifications;
  final List<AssetMovementRecord> movementHistory;
  final double cumulativeRepairCost;
  final bool exceedsReplacementThreshold;
  final String? location;

  String get displayCode => assetCode ?? '#$id';

  String get displayName => name ?? assetCode ?? 'Asset #$id';

  String get displayLocation {
    if (location != null && location!.trim().isNotEmpty) return location!;
    final parts = [
      buildingName,
      if (floorName != null) 'Flr $floorName',
      roomName,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    return parts.isEmpty ? 'No location' : parts.join(' - ');
  }

  Asset copyWith({String? status}) {
    return Asset(
      id: id,
      assetDetailsId: assetDetailsId,
      assetCode: assetCode,
      name: name,
      subcategory: subcategory,
      brand: brand,
      model: model,
      serialNumber: serialNumber,
      condition: condition,
      description: description,
      price: price,
      quantity: quantity,
      status: status ?? this.status,
      categoryId: categoryId,
      categoryName: categoryName,
      roomId: roomId,
      roomName: roomName,
      roomCode: roomCode,
      floorId: floorId,
      floorName: floorName,
      buildingId: buildingId,
      buildingName: buildingName,
      buildingShortcut: buildingShortcut,
      supplierId: supplierId,
      supplierName: supplierName,
      datePurchased: datePurchased,
      dateDelivered: dateDelivered,
      warrantyMonths: warrantyMonths,
      warrantyEndDate: warrantyEndDate,
      warrantyProvider: warrantyProvider,
      assetImage: assetImage,
      encodedByName: encodedByName,
      createdAt: createdAt,
      specifications: specifications,
      movementHistory: movementHistory,
      cumulativeRepairCost: cumulativeRepairCost,
      exceedsReplacementThreshold: exceedsReplacementThreshold,
      location: location,
    );
  }

  /// Builds a `PATCH /api/asset/update/:id` payload that changes `status`
  /// while preserving all non-status fields that `assetController.updateAsset`
  /// unconditionally overwrites, and omitting `date_*`, `warranty_*`,
  /// `delivery_batch_id`, and `asset_image` so existing values stay untouched.
  Map<String, dynamic> toPreservingUpdatePayload(String newStatus) {
    return {
      'name': name?.trim().isNotEmpty == true ? name!.trim() : displayCode,
      'subcategory': subcategory,
      'serial_number': serialNumber,
      'brand': brand,
      'description': description,
      'price': price,
      'supplier_id': supplierId,
      'category_id': categoryId,
      'room_id': roomId,
      'status': newStatus,
      'specifications': specifications.map((s) => s.toJson()).toList(),
    };
  }

  /// Full JSON snapshot used for local SQLite offline caching.
  Map<String, dynamic> toCacheJson() {
    return {
      'id': id,
      'asset_details_id': assetDetailsId,
      'asset_code': assetCode,
      'name': name,
      'subcategory': subcategory,
      'brand': brand,
      'model': model,
      'serial_number': serialNumber,
      'condition': condition,
      'description': description,
      'price': price,
      'quantity': quantity,
      'status': status,
      'category_id': categoryId,
      'category_name': categoryName,
      'room_id': roomId,
      'room_name': roomName,
      'room_code': roomCode,
      'floor_id': floorId,
      'floor_name': floorName,
      'building_id': buildingId,
      'building_name': buildingName,
      'building_shortcut': buildingShortcut,
      'supplier_id': supplierId,
      'supplier_name': supplierName,
      'date_purchased': datePurchased,
      'date_delivered': dateDelivered,
      'warranty_months': warrantyMonths,
      'warranty_end_date': warrantyEndDate,
      'warranty_provider': warrantyProvider,
      'asset_image': assetImage,
      'encoded_by_name': encodedByName,
      'created_at': createdAt,
      'specifications': specifications.map((s) => s.toJson()).toList(),
      'movement_history': movementHistory.map((m) => m.toJson()).toList(),
      'cumulative_repair_cost': cumulativeRepairCost,
      'exceeds_replacement_threshold': exceedsReplacementThreshold,
      'location': location,
    };
  }

  static int? _toInt(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim());
  }

  static double? _toDouble(Object? raw) {
    if (raw == null) return null;
    if (raw is double) return raw;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString().trim());
  }

  static String? _nonEmpty(Object? raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }

  static String? _joinNonEmpty(List<String?> parts) {
    final joined =
        parts.whereType<String>().where((s) => s.isNotEmpty).join(' ').trim();
    return joined.isEmpty ? null : joined;
  }

  static List<AssetSpecification> _parseSpecs(Object? raw) {
    final result = <AssetSpecification>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final specName =
              _nonEmpty(item['spec_name']) ?? _nonEmpty(item['name']);
          final specVal = item['spec_value'] ?? item['value'];
          if (specName != null) {
            result.add(
              AssetSpecification(
                name: specName,
                value: specVal != null ? specVal.toString() : '—',
              ),
            );
          }
        }
      }
    } else if (raw is Map) {
      raw.forEach((key, val) {
        final k = key.toString().trim();
        if (k.isNotEmpty) {
          result.add(
            AssetSpecification(
              name: k,
              value: val != null ? val.toString() : '—',
            ),
          );
        }
      });
    }
    return List.unmodifiable(result);
  }

  static List<AssetMovementRecord> _parseMovements(Object? raw) {
    if (raw is! List) return const [];
    final records = <AssetMovementRecord>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        records.add(AssetMovementRecord.fromJson(item));
      } else if (item is Map) {
        records.add(
          AssetMovementRecord.fromJson(
            item.map((k, v) => MapEntry(k.toString(), v)),
          ),
        );
      }
    }
    return List.unmodifiable(records);
  }
}

class RoomInventorySummary {
  const RoomInventorySummary({
    required this.roomId,
    required this.roomName,
    required this.buildingName,
    required this.floorName,
    required this.assets,
    required this.totalAssets,
    required this.totalValuation,
  });

  factory RoomInventorySummary.fromAssets({
    required int roomId,
    required String roomName,
    required String buildingName,
    required String floorName,
    required List<Asset> assets,
  }) {
    final totals = recomputeTotals(assets);
    return RoomInventorySummary(
      roomId: roomId,
      roomName: roomName,
      buildingName: buildingName,
      floorName: floorName,
      assets: List.unmodifiable(assets),
      totalAssets: totals.totalAssets,
      totalValuation: totals.totalValuation,
    );
  }

  final int roomId;
  final String roomName;
  final String buildingName;
  final String floorName;
  final List<Asset> assets;
  final int totalAssets;
  final double totalValuation;

  RoomInventorySummary withUpdatedAsset(Asset updated) {
    final nextAssets = assets
        .map((item) => item.id == updated.id ? updated : item)
        .toList();
    return RoomInventorySummary.fromAssets(
      roomId: roomId,
      roomName: roomName,
      buildingName: buildingName,
      floorName: floorName,
      assets: nextAssets,
    );
  }

  static ({int totalAssets, double totalValuation}) recomputeTotals(
    List<Asset> assets,
  ) {
    var totalValuation = 0.0;
    for (final a in assets) {
      final price = (a.price != null && a.price!.isFinite) ? a.price! : 0.0;
      totalValuation += price;
    }
    return (
      totalAssets: assets.length,
      totalValuation: totalValuation,
    );
  }
}
