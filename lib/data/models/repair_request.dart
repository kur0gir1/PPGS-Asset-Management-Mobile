import 'dart:typed_data';

class RepairImageAttachment {
  const RepairImageAttachment({
    required this.bytes,
    required this.filename,
    required this.contentType,
    this.localPath,
  });

  final Uint8List bytes;
  final String filename;
  final String contentType;
  final String? localPath;
}

class RepairRequestPayload {
  const RepairRequestPayload({
    required this.message,
    this.location,
    this.assetId,
    this.assetCode,
    this.assetName,
    this.roomId,
    this.roomName,
    this.buildingName,
  });

  final String message;
  final String? location;
  final int? assetId;
  final String? assetCode;
  final String? assetName;
  final int? roomId;
  final String? roomName;
  final String? buildingName;

  Map<String, dynamic> toJson() => {
        'message': message,
        'location': location?.trim().isNotEmpty == true ? location!.trim() : null,
        'asset_id': assetId,
        'asset_code':
            assetCode?.trim().isNotEmpty == true ? assetCode!.trim() : null,
        'asset_name':
            assetName?.trim().isNotEmpty == true ? assetName!.trim() : null,
        'room_id': roomId,
        'room_name':
            roomName?.trim().isNotEmpty == true ? roomName!.trim() : null,
        'building_name': buildingName?.trim().isNotEmpty == true
            ? buildingName!.trim()
            : null,
      };

  Map<String, String> toMultipartFields() {
    final fields = <String, String>{};
    toJson().forEach((key, value) {
      if (value != null) {
        fields[key] = value.toString();
      }
    });
    return fields;
  }
}

class RepairRequestRecord {
  const RepairRequestRecord({
    required this.id,
    required this.requestCode,
    required this.status,
    required this.message,
    this.location,
    this.assetCode,
    this.assetName,
    this.roomName,
    this.buildingName,
  });

  factory RepairRequestRecord.fromJson(Map<String, dynamic> json) {
    return RepairRequestRecord(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      requestCode: (json['request_code'] ?? '').toString(),
      status: (json['status'] ?? 'Pending').toString(),
      message: (json['message'] ?? '').toString(),
      location: json['location']?.toString(),
      assetCode: json['asset_code']?.toString(),
      assetName: json['asset_name']?.toString(),
      roomName: json['room_name']?.toString(),
      buildingName: json['building_name']?.toString(),
    );
  }

  final int id;
  final String requestCode;
  final String status;
  final String message;
  final String? location;
  final String? assetCode;
  final String? assetName;
  final String? roomName;
  final String? buildingName;
}

class RepairReportsSummary {
  const RepairReportsSummary({
    this.total = 0,
    this.pendingCount = 0,
    this.activeCount = 0,
    this.completedCount = 0,
    this.condemnedCount = 0,
    this.flagged30Count = 0,
  });

  static const RepairReportsSummary empty = RepairReportsSummary();

  factory RepairReportsSummary.fromJson(Map<String, dynamic> json) {
    int toInt(Object? v) =>
        v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
    return RepairReportsSummary(
      total: toInt(json['total']),
      pendingCount: toInt(json['pending_count']),
      activeCount: toInt(json['active_count']),
      completedCount: toInt(json['completed_count']),
      condemnedCount: toInt(json['condemned_count']),
      flagged30Count: toInt(json['flagged_30_count']),
    );
  }

  final int total;
  final int pendingCount;
  final int activeCount;
  final int completedCount;
  final int condemnedCount;
  final int flagged30Count;
}
