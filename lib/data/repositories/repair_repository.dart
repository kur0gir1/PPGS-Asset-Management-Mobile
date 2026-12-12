import '../../core/constants/roles.dart';
import '../local/offline_database.dart';
import '../models/asset.dart';
import '../models/infrastructure.dart';
import '../models/repair_request.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import 'asset_repository.dart';

class RepairRepository {
  RepairRepository({
    required this._apiClient,
    required this._assetRepository,
    required this._offlineDb,
  });

  static const int maxImageBytes = 5 * 1024 * 1024;
  static const Map<String, String> allowedMimeByExtension = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  final ApiClient _apiClient;
  final AssetRepository _assetRepository;
  final OfflineDatabase _offlineDb;

  Future<({List<Asset> assets, List<Room> rooms})> fetchReferenceData(
    UserProfile user,
  ) async {
    if (!canSubmitRepairRequestRole(user.role)) {
      return (assets: const <Asset>[], rooms: const <Room>[]);
    }

    if (!canBrowseRepairAssetPicker(user.role)) {
      final rooms = await _assetRepository.fetchRooms(user, forRepair: true);
      return (assets: const <Asset>[], rooms: rooms);
    }

    final results = await Future.wait([
      _assetRepository.fetchAllAssets(user),
      _assetRepository.fetchRooms(user, forRepair: true),
    ]);
    return (
      assets: results[0] as List<Asset>,
      rooms: results[1] as List<Room>,
    );
  }

  Future<Asset?> lookupAssetForRepair(String rawInput, UserProfile user) =>
      _assetRepository.lookupSingleAssetForRepair(rawInput, user);

  Future<RepairReportsSummary> fetchRepairReportsSummary(UserProfile user) async {
    if (!canAccessInventoryRole(user.role)) return RepairReportsSummary.empty;
    try {
      final decoded = await _apiClient.getJson('/repair-request/summary');
      if (decoded is Map<String, dynamic>) {
        return RepairReportsSummary.fromJson(decoded);
      }
      return RepairReportsSummary.empty;
    } on ApiException {
      return RepairReportsSummary.empty;
    }
  }

  /// Sends a validated repair request directly to `POST /api/notification`.
  Future<RepairRequestRecord?> pushRepairRequestOnline({
    required RepairRequestPayload payload,
    RepairImageAttachment? image,
  }) async {
    final dynamic decoded;
    if (image == null) {
      decoded = await _apiClient.postJson(
        '/notification',
        body: payload.toJson(),
      );
    } else {
      final validated = validateAttachment(image);
      decoded = await _apiClient.postMultipart(
        '/notification',
        fields: payload.toMultipartFields(),
        fileFieldName: 'asset_image',
        fileBytes: validated.bytes,
        filename: validated.filename,
        contentType: validated.contentType,
      );
    }

    if (decoded is Map<String, dynamic> &&
        decoded['notification'] is Map<String, dynamic>) {
      return RepairRequestRecord.fromJson(
        decoded['notification'] as Map<String, dynamic>,
      );
    }
    return null;
  }

  /// Validates and submits a repair request online, or queues it in SQLite
  /// `sync_outbox` (with image bytes preserved) when offline.
  Future<({RepairRequestRecord? record, bool queuedOffline})>
      submitRepairRequest({
    required RepairRequestPayload payload,
    required UserProfile user,
    RepairImageAttachment? image,
  }) async {
    if (!canSubmitRepairRequestRole(user.role)) {
      throw ApiException(
        'Your account role cannot submit repair requests.',
        statusCode: 403,
      );
    }

    final cleanMessage = payload.message.trim();
    if (cleanMessage.isEmpty) {
      throw ApiException('Please enter an issue description.');
    }
    if (cleanMessage.length > 4000) {
      throw ApiException('Issue description must be 4000 characters or fewer.');
    }

    final validatedImage = image != null ? validateAttachment(image) : null;
    final normalizedPayload = RepairRequestPayload(
      message: cleanMessage,
      location: payload.location,
      assetId: payload.assetId,
      assetCode: payload.assetCode,
      assetName: payload.assetName,
      roomId: payload.roomId,
      roomName: payload.roomName,
      buildingName: payload.buildingName,
    );

    try {
      final record = await pushRepairRequestOnline(
        payload: normalizedPayload,
        image: validatedImage,
      );
      return (record: record, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      await _offlineDb.enqueueRepairRequest(
        payload: normalizedPayload,
        userId: user.id,
        image: validatedImage,
      );
      return (record: null, queuedOffline: true);
    }
  }

  /// Ensures photo meets `backend/middleware/assetUpload.js` constraints:
  /// <= 5 MB and JPG, JPEG, PNG, or WEBP with matching MIME + extension.
  static RepairImageAttachment validateAttachment(RepairImageAttachment image) {
    if (image.bytes.isEmpty) {
      throw ApiException('Selected image is empty.');
    }
    if (image.bytes.length > maxImageBytes) {
      throw ApiException('Image must be 5 MB or smaller.');
    }

    final lowerName = image.filename.trim().toLowerCase();
    final dotIndex = lowerName.lastIndexOf('.');
    var ext = dotIndex >= 0 ? lowerName.substring(dotIndex + 1) : '';
    var contentType = image.contentType.trim().toLowerCase();

    if (contentType == 'image/jpg') {
      contentType = 'image/jpeg';
    }

    if (!allowedMimeByExtension.containsKey(ext)) {
      if (contentType == 'image/jpeg') {
        ext = 'jpg';
      } else if (contentType == 'image/png') {
        ext = 'png';
      } else if (contentType == 'image/webp') {
        ext = 'webp';
      } else {
        throw ApiException('Only JPG, JPEG, PNG, and WEBP images are allowed.');
      }
    }

    final expectedMime = allowedMimeByExtension[ext]!;
    if (contentType.isEmpty) {
      contentType = expectedMime;
    } else if (contentType != expectedMime) {
      if (contentType == 'image/jpeg') {
        ext = 'jpg';
      } else if (contentType == 'image/png') {
        ext = 'png';
      } else if (contentType == 'image/webp') {
        ext = 'webp';
      } else {
        throw ApiException('Only JPG, JPEG, PNG, and WEBP images are allowed.');
      }
    }

    final baseName = dotIndex > 0
        ? image.filename.substring(0, dotIndex)
        : (image.filename.trim().isNotEmpty
            ? image.filename.trim()
            : 'repair-request');

    return RepairImageAttachment(
      bytes: image.bytes,
      filename: '$baseName.$ext',
      contentType: contentType,
      localPath: image.localPath,
    );
  }
}
