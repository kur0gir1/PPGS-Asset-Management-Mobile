class Building {
  const Building({
    required this.id,
    required this.name,
    this.shortcut,
  });

  factory Building.fromJson(Map<String, dynamic> json) => Building(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        name: (json['name'] ?? json['building_name'] ?? '').toString().trim(),
        shortcut: json['shortcut']?.toString(),
      );

  final int id;
  final String name;
  final String? shortcut;
}

class Floor {
  const Floor({
    required this.id,
    required this.name,
    required this.buildingId,
  });

  factory Floor.fromJson(Map<String, dynamic> json) => Floor(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        name: (json['name'] ?? json['floor_name'] ?? '').toString().trim(),
        buildingId: int.tryParse(json['building_id']?.toString() ?? '') ?? 0,
      );

  final int id;
  final String name;
  final int buildingId;
}

class Room {
  const Room({
    required this.id,
    required this.name,
    this.floorId,
    this.floorName,
    this.buildingId,
    this.buildingName,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    final building = json['building'] is Map<String, dynamic>
        ? json['building'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return Room(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: (json['room_name'] ?? json['name'] ?? '').toString().trim(),
      floorId: int.tryParse(json['floor_id']?.toString() ?? ''),
      floorName: json['floor_name']?.toString().trim(),
      buildingId: int.tryParse(
        (json['building_id'] ?? building['id'])?.toString() ?? '',
      ),
      buildingName: (json['building_name'] ??
              building['name'] ??
              building['building_name'])
          ?.toString()
          .trim(),
    );
  }

  final int id;
  final String name;
  final int? floorId;
  final String? floorName;
  final int? buildingId;
  final String? buildingName;

  String get displayLocation {
    if (buildingName != null && buildingName!.isNotEmpty) {
      return '$name — $buildingName';
    }
    return name;
  }
}

class AssetCategory {
  const AssetCategory({
    required this.id,
    required this.name,
    this.shortcut,
  });

  factory AssetCategory.fromJson(Map<String, dynamic> json) => AssetCategory(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        name: (json['name'] ?? json['category_name'] ?? '').toString().trim(),
        shortcut: json['shortcut']?.toString(),
      );

  final int id;
  final String name;
  final String? shortcut;
}
