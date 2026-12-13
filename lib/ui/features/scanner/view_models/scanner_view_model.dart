import 'package:flutter/foundation.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/utils/qr_parser.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/asset_repository.dart';
import '../../../../data/services/pdf_report_service.dart';

class ScannerViewModel extends ChangeNotifier {
  ScannerViewModel({
    required this._assetRepository,
    required this._pdfReportService,
  });

  final AssetRepository _assetRepository;
  final PdfReportService _pdfReportService;

  bool _scanLocked = false;
  bool get scanLocked => _scanLocked;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  bool _isExportingPdf = false;
  bool get isExportingPdf => _isExportingPdf;

  Asset? _foundAsset;
  Asset? get foundAsset => _foundAsset;

  RoomInventorySummary? _roomSummary;
  RoomInventorySummary? get roomSummary => _roomSummary;

  String _roomSearchQuery = '';
  String get roomSearchQuery => _roomSearchQuery;

  String _roomStatusFilter = 'all';
  String get roomStatusFilter => _roomStatusFilter;

  final Map<int, String> _roomStatusDrafts = {};
  String _singleAssetStatusDraft = 'in_use';
  String get singleAssetStatusDraft => _singleAssetStatusDraft;

  String draftStatusForAsset(Asset asset) {
    return _roomStatusDrafts[asset.id] ??
        normalizeAssetStatusKey(asset.status);
  }

  void setRoomAssetDraft(int assetId, String status) {
    _roomStatusDrafts[assetId] = status;
    notifyListeners();
  }

  void setSingleAssetDraft(String status) {
    _singleAssetStatusDraft = status;
    notifyListeners();
  }

  void setRoomSearchQuery(String query) {
    if (_roomSearchQuery != query) {
      _roomSearchQuery = query;
      notifyListeners();
    }
  }

  void setRoomStatusFilter(String status) {
    final normalized = status == 'all' ? 'all' : normalizeAssetStatusKey(status);
    if (_roomStatusFilter != normalized) {
      _roomStatusFilter = normalized;
      notifyListeners();
    }
  }

  List<Asset> get filteredRoomAssets {
    final assets = _roomSummary?.assets ?? const <Asset>[];
    final q = _roomSearchQuery.trim().toLowerCase();
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

    return assets.where((item) {
      if (_roomStatusFilter != 'all') {
        final st = normalizeAssetStatusKey(item.status);
        final matchesStatus = _roomStatusFilter == 'under_maintenance'
            ? (st == 'under_maintenance' || st == 'maintenance')
            : st == _roomStatusFilter;
        if (!matchesStatus) return false;
      }

      if (tokens.isEmpty) return true;
      final corpus = [
        item.id.toString(),
        item.assetCode,
        item.name,
        item.brand,
        item.model,
        item.serialNumber,
        item.categoryName,
        item.status,
        getAssetStatusLabel(item.status),
      ].whereType<String>().join(' ').toLowerCase();
      final compactCorpus = corpus.replaceAll(RegExp(r'[^a-z0-9]'), '');

      return tokens.every((token) {
        final compactToken = token.replaceAll(RegExp(r'[^a-z0-9]'), '');
        return corpus.contains(token) ||
            (compactToken.isNotEmpty && compactCorpus.contains(compactToken));
      });
    }).toList();
  }

  void selectAssetFromRoom(Asset asset) {
    _foundAsset = asset;
    final draft = _roomStatusDrafts[asset.id] ??
        normalizeAssetStatusKey(asset.status);
    _singleAssetStatusDraft =
        isValidAssetStatus(draft) ? draft : 'in_use';
    notifyListeners();
  }

  void returnToRoomInventory() {
    _foundAsset = null;
    notifyListeners();
  }

  void resetScan() {
    _scanLocked = false;
    _isLoading = false;
    _foundAsset = null;
    _roomSummary = null;
    _roomSearchQuery = '';
    _roomStatusFilter = 'all';
    _roomStatusDrafts.clear();
    notifyListeners();
  }

  Future<({bool openModal, String? error})> handleScannedCode(
    String rawData,
    UserProfile user,
  ) async {
    if (_scanLocked || _isLoading) {
      return (openModal: false, error: null);
    }

    if (!canAccessInventoryRole(user.role)) {
      return (
        openModal: false,
        error: 'Your account role cannot access inventory scanning.',
      );
    }

    _scanLocked = true;
    _isLoading = true;
    notifyListeners();

    try {
      final parsed = parseScannedQrData(rawData);
      if (parsed.isRoomQr && parsed.roomId != null) {
        return await loadRoomById(
          parsed.roomId!,
          user,
          fallbackRoomName: parsed.roomName,
          fallbackBuildingName: parsed.buildingName,
          fallbackFloorName: parsed.floorName,
        );
      }

      _roomSummary = null;
      _roomStatusDrafts.clear();
      _roomSearchQuery = '';
      _roomStatusFilter = 'all';

      final asset = await _assetRepository.fetchAssetByTagOrId(rawData, user);
      if (asset == null) {
        return (
          openModal: false,
          error: isRoomScopedRole(user.role)
              ? 'Asset not found or outside your assigned room scope.'
              : 'Asset not found. Please check the QR code or code and try again.',
        );
      }

      _foundAsset = asset;
      final norm = normalizeAssetStatusKey(asset.status);
      _singleAssetStatusDraft = isValidAssetStatus(norm) ? norm : 'in_use';
      return (openModal: true, error: null);
    } catch (err) {
      return (openModal: false, error: 'Error reading QR code: $err');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<({bool openModal, String? error})> loadRoomById(
    int roomId,
    UserProfile user, {
    String? fallbackRoomName,
    String? fallbackBuildingName,
    String? fallbackFloorName,
  }) async {
    if (!canViewRoomForUser(
      role: user.role,
      assignedRoomIds: user.roomIds,
      roomId: roomId,
    )) {
      return (
        openModal: false,
        error: 'Access denied. You can only view rooms assigned to your office.',
      );
    }

    _scanLocked = true;
    _isLoading = true;
    notifyListeners();

    try {
      final summary = await _assetRepository.fetchRoomInventory(
        roomId: roomId,
        fallbackRoomName: fallbackRoomName,
        fallbackBuildingName: fallbackBuildingName,
        fallbackFloorName: fallbackFloorName,
        user: user,
      );
      _roomSummary = summary;
      _roomStatusDrafts
        ..clear()
        ..addEntries(
          summary.assets.map(
            (a) => MapEntry(a.id, normalizeAssetStatusKey(a.status)),
          ),
        );
      _roomSearchQuery = '';
      _roomStatusFilter = 'all';
      _foundAsset = null;
      return (openModal: true, error: null);
    } catch (err) {
      return (openModal: false, error: 'Could not load room inventory: $err');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<({bool success, bool queuedOffline, String? error, Asset? updated})>
      saveStatus({
    required Asset asset,
    required String newStatus,
    required UserProfile user,
  }) async {
    if (_isSaving) {
      return (
        success: false,
        queuedOffline: false,
        error: null,
        updated: null,
      );
    }
    if (!canEditAssetStatusForUser(
      role: user.role,
      assignedRoomIds: user.roomIds,
      assetRoomId: asset.roomId,
    )) {
      return (
        success: false,
        queuedOffline: false,
        error: 'This account cannot update this asset status.',
        updated: null,
      );
    }

    _isSaving = true;
    notifyListeners();

    try {
      final result = await _assetRepository.updateAssetStatus(
        assetId: asset.id,
        newStatus: newStatus,
        user: user,
      );
      final updated = result.asset;
      _roomStatusDrafts[updated.id] = normalizeAssetStatusKey(updated.status);
      if (_roomSummary != null) {
        _roomSummary = _roomSummary!.withUpdatedAsset(updated);
      }
      if (_foundAsset?.id == updated.id) {
        _foundAsset = updated;
        _singleAssetStatusDraft = normalizeAssetStatusKey(updated.status);
      }
      return (
        success: true,
        queuedOffline: result.queuedOffline,
        error: null,
        updated: updated,
      );
    } catch (err) {
      return (
        success: false,
        queuedOffline: false,
        error: err.toString(),
        updated: null,
      );
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<String?> exportFoundAssetPdf(UserProfile user) async {
    final asset = _foundAsset;
    if (asset == null || _isExportingPdf) return null;
    _isExportingPdf = true;
    notifyListeners();
    try {
      var enriched = asset;
      try {
        final refreshed = await _assetRepository.fetchAssetById(asset.id, user);
        if (refreshed != null) {
          enriched = refreshed;
        }
      } catch (_) {}
      await _pdfReportService.shareOrPrintAssetPdf(enriched);
      return null;
    } catch (err) {
      return err.toString();
    } finally {
      _isExportingPdf = false;
      notifyListeners();
    }
  }
}
