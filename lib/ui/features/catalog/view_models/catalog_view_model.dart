import 'package:flutter/foundation.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/asset_repository.dart';

class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({required this._assetRepository});

  final AssetRepository _assetRepository;

  List<Asset> _assets = const [];
  List<String> _categories = defaultAssetCategories;
  List<String> get categories => _categories;

  String _selectedCategory = 'All';
  String get selectedCategory => _selectedCategory;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> load(UserProfile user, {String? initialCategory}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _assetRepository.fetchAllAssets(user),
        _assetRepository.fetchCategories(),
      ]);
      _assets = results[0] as List<Asset>;
      _categories = results[1] as List<String>;

      if (initialCategory != null && initialCategory.trim().isNotEmpty) {
        final target = _normalizeCategory(initialCategory);
        for (final cat in _categories) {
          if (_normalizeCategory(cat) == target) {
            _selectedCategory = cat;
            break;
          }
        }
      }
    } catch (err) {
      _error = err.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery != query) {
      _searchQuery = query;
      notifyListeners();
    }
  }

  List<Asset> get filteredAssets {
    final normalizedSelected = _normalizeCategory(_selectedCategory);
    final query = _searchQuery.trim().toLowerCase();

    return _assets.where((item) {
      final itemCategory = _normalizeCategory(item.categoryName ?? '');
      final matchesCategory =
          _selectedCategory == 'All' || itemCategory == normalizedSelected;
      if (!matchesCategory) return false;
      if (query.isEmpty) return true;

      final searchableValues = [
        item.id.toString(),
        item.assetCode,
        item.name,
        item.brand,
        item.serialNumber,
        item.location,
        item.buildingName,
        item.floorName,
        item.roomName,
        item.categoryName,
        item.status,
        item.supplierName,
        item.description,
      ];

      return searchableValues.any((value) {
        final str = (value ?? '').toLowerCase();
        if (str.isEmpty) return false;
        return str
            .split(RegExp(r'[^a-z0-9]+', caseSensitive: false))
            .any((word) => word.startsWith(query));
      });
    }).toList();
  }

  static String _normalizeCategory(String value) {
    return value
        .replaceAll(RegExp(r'[_-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }
}
