import 'package:flutter/foundation.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/asset_repository.dart';
import '../../../../data/services/pdf_report_service.dart';

class AssetDetailViewModel extends ChangeNotifier {
  AssetDetailViewModel({
    required this._assetRepository,
    required this._pdfReportService,
  });

  final AssetRepository _assetRepository;
  final PdfReportService _pdfReportService;

  Asset? _asset;
  Asset? get asset => _asset;

  String _selectedStatus = 'in_use';
  String get selectedStatus => _selectedStatus;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  bool _isExportingPdf = false;
  bool get isExportingPdf => _isExportingPdf;

  String? _error;
  String? get error => _error;

  Future<void> load(String tagOrId, UserProfile user) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await _assetRepository.fetchAssetByTagOrId(tagOrId, user);
      _asset = fetched;
      if (fetched != null) {
        final norm = normalizeAssetStatusKey(fetched.status);
        _selectedStatus = isValidAssetStatus(norm) ? norm : 'in_use';
      }
    } catch (err) {
      _error = err.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSelectedStatus(String status) {
    if (_selectedStatus != status) {
      _selectedStatus = status;
      notifyListeners();
    }
  }

  Future<({bool success, bool queuedOffline, String? error, Asset? updated})>
      saveStatus(
    UserProfile user,
  ) async {
    final current = _asset;
    if (current == null || _isSaving) {
      return (
        success: false,
        queuedOffline: false,
        error: 'Asset not loaded.',
        updated: null,
      );
    }
    if (!canEditAssetStatusForUser(
      role: user.role,
      assignedRoomIds: user.roomIds,
      assetRoomId: current.roomId,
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
        assetId: current.id,
        newStatus: _selectedStatus,
        user: user,
      );
      _asset = result.asset;
      _selectedStatus = normalizeAssetStatusKey(result.asset.status);
      return (
        success: true,
        queuedOffline: result.queuedOffline,
        error: null,
        updated: result.asset,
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

  Future<String?> exportPdf() async {
    final current = _asset;
    if (current == null || _isExportingPdf) return null;
    _isExportingPdf = true;
    notifyListeners();
    try {
      await _pdfReportService.shareOrPrintAssetPdf(current);
      return null;
    } catch (err) {
      return err.toString();
    } finally {
      _isExportingPdf = false;
      notifyListeners();
    }
  }
}
