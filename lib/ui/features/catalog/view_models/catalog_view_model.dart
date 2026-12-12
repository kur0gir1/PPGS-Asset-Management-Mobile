import 'package:flutter/foundation.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/utils/qr_parser.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/infrastructure.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/asset_repository.dart';

enum CatalogSort {
  newest('Newest'),
  codeAsc('Code A–Z'),
  nameAsc('Name A–Z'),
  priceDesc('Highest Price');

  const CatalogSort(this.label);
  final String label;
}

class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({required this._assetRepository});

  final AssetRepository _assetRepository;

  List<Asset> _assets = const [];
  List<Room> _rooms = const [];
  List<Room> get rooms => _rooms;

  List<String> _categories = defaultAssetCategories;
  List<String> get categories => _categories;

  String _selectedCategory = 'All';
  String get selectedCategory => _selectedCategory;

  String _selectedStatus = 'all';
  String get selectedStatus => _selectedStatus;

  int? _selectedRoomId;
  int? get selectedRoomId => _selectedRoomId;

  CatalogSort _sortBy = CatalogSort.newest;
  CatalogSort get sortBy => _sortBy;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> load(
    UserProfile user, {
    String? initialCategory,
    String? initialStatus,
  }) async {
    if (!canAccessInventoryRole(user.role)) {
      _assets = const [];
      _rooms = const [];
      _categories = const ['All'];
      _isLoading = false;
      _error = null;
      notifyListeners();
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final scopedAssets = await _assetRepository.fetchAllAssets(user);
      final results = await Future.wait([
        _assetRepository.fetchCategories(user, scopedAssets: scopedAssets),
        _assetRepository.fetchRooms(user).catchError((_) => const <Room>[]),
      ]);
      _assets = scopedAssets;
      _categories = results[0] as List<String>;
      _rooms = results[1] as List<Room>;

      // Ensure active filters stay valid for the user's current scope.
      if (!_categories.contains(_selectedCategory)) {
        _selectedCategory = 'All';
      }
      if (_selectedRoomId != null &&
          !_rooms.any((r) => r.id == _selectedRoomId)) {
        _selectedRoomId = null;
      }

      if (initialCategory != null && initialCategory.trim().isNotEmpty) {
        applyInitialFilters(category: initialCategory, notify: false);
      }
      if (initialStatus != null && initialStatus.trim().isNotEmpty) {
        applyInitialFilters(status: initialStatus, notify: false);
      }
    } catch (err) {
      _error = err.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void applyInitialFilters({
    String? category,
    String? status,
    bool notify = true,
  }) {
    var changed = false;
    if (category != null && category.trim().isNotEmpty) {
      final target = _normalizeCategory(category);
      for (final cat in _categories) {
        if (_normalizeCategory(cat) == target && _selectedCategory != cat) {
          _selectedCategory = cat;
          changed = true;
          break;
        }
      }
    }
    if (status != null && status.trim().isNotEmpty) {
      final norm = normalizeAssetStatusKey(status);
      if (norm == 'all' || isValidAssetStatus(norm) || norm == 'maintenance') {
        final effective = norm == 'maintenance' ? 'under_maintenance' : norm;
        if (_selectedStatus != effective) {
          _selectedStatus = effective;
          changed = true;
        }
      }
    }
    if (changed && notify) notifyListeners();
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      notifyListeners();
    }
  }

  void setStatus(String status) {
    final normalized = status == 'all' ? 'all' : normalizeAssetStatusKey(status);
    if (_selectedStatus != normalized) {
      _selectedStatus = normalized;
      notifyListeners();
    }
  }

  void setRoomId(int? roomId) {
    if (_selectedRoomId != roomId) {
      _selectedRoomId = roomId;
      notifyListeners();
    }
  }

  void setSortBy(CatalogSort sort) {
    if (_sortBy != sort) {
      _sortBy = sort;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery != query) {
      _searchQuery = query;
      notifyListeners();
    }
  }

  void clearFilters() {
    _selectedCategory = 'All';
    _selectedStatus = 'all';
    _selectedRoomId = null;
    _searchQuery = '';
    _sortBy = CatalogSort.newest;
    notifyListeners();
  }

  int get activeFilterCount {
    var count = 0;
    if (_selectedCategory != 'All') count++;
    if (_selectedStatus != 'all') count++;
    if (_selectedRoomId != null) count++;
    if (_searchQuery.trim().isNotEmpty) count++;
    if (_sortBy != CatalogSort.newest) count++;
    return count;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  List<Asset> get filteredAssets {
    final normalizedSelectedCat = _normalizeCategory(_selectedCategory);
    final rawQuery = _searchQuery.trim();
    final lowerQuery = rawQuery.toLowerCase();

    // Check if the search box contains a QR URL, deep link, or JSON payload.
    final bool isStructuredQr = rawQuery.contains('://') ||
        rawQuery.contains('?') ||
        (rawQuery.startsWith('{') && rawQuery.endsWith('}'));
    final ParsedQrData? parsedQr =
        isStructuredQr ? parseScannedQrData(rawQuery) : null;

    final tokens = lowerQuery
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final list = _assets.where((item) {
      final itemCategory = _normalizeCategory(item.categoryName ?? '');
      final matchesCategory =
          _selectedCategory == 'All' || itemCategory == normalizedSelectedCat;
      if (!matchesCategory) return false;

      if (_selectedStatus != 'all') {
        final itemStatus = normalizeAssetStatusKey(item.status);
        final matchesStatus = _selectedStatus == 'under_maintenance'
            ? (itemStatus == 'under_maintenance' || itemStatus == 'maintenance')
            : itemStatus == _selectedStatus;
        if (!matchesStatus) return false;
      }

      if (_selectedRoomId != null && item.roomId != _selectedRoomId) {
        return false;
      }

      if (rawQuery.isEmpty) return true;

      if (parsedQr != null) {
        if (parsedQr.isRoomQr &&
            parsedQr.roomId != null &&
            item.roomId == parsedQr.roomId) {
          return true;
        }
        final itemCodeCompact = _compact(item.assetCode);
        final itemSerialCompact = _compact(item.serialNumber);
        if (parsedQr.assetId != null && item.id == parsedQr.assetId) {
          return true;
        }
        if (parsedQr.assetCode != null &&
            itemCodeCompact.isNotEmpty &&
            itemCodeCompact == _compact(parsedQr.assetCode)) {
          return true;
        }
        for (final cand in parsedQr.candidateCodes) {
          final cCompact = _compact(cand);
          if (cCompact.isEmpty) continue;
          if (itemCodeCompact == cCompact ||
              itemSerialCompact == cCompact ||
              item.id.toString() == cand.trim()) {
            return true;
          }
        }
      }

      final corpus = [
        item.id.toString(),
        item.assetCode,
        item.name,
        item.subcategory,
        item.brand,
        item.model,
        item.serialNumber,
        item.location,
        item.buildingName,
        item.buildingShortcut,
        item.floorName,
        item.roomName,
        item.roomCode,
        item.categoryName,
        item.status,
        getAssetStatusLabel(item.status),
        item.supplierName,
        item.description,
      ].whereType<String>().join(' ').toLowerCase();
      final compactCorpus = _compact(corpus);

      return tokens.every((token) {
        final compactToken = _compact(token);
        return corpus.contains(token) ||
            (compactToken.isNotEmpty && compactCorpus.contains(compactToken));
      });
    }).toList();

    switch (_sortBy) {
      case CatalogSort.newest:
        list.sort((a, b) => b.id.compareTo(a.id));
      case CatalogSort.codeAsc:
        list.sort(
          (a, b) => a.displayCode
              .toLowerCase()
              .compareTo(b.displayCode.toLowerCase()),
        );
      case CatalogSort.nameAsc:
        list.sort(
          (a, b) => a.displayName
              .toLowerCase()
              .compareTo(b.displayName.toLowerCase()),
        );
      case CatalogSort.priceDesc:
        list.sort((a, b) => (b.price ?? -1).compareTo(a.price ?? -1));
    }
    return list;
  }

  static String _normalizeCategory(String value) {
    return value
        .replaceAll(RegExp(r'[_-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  static String _compact(String? value) =>
      (value ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
