import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';

class AssetStatusOption {
  const AssetStatusOption({required this.value, required this.label});

  final String value;
  final String label;
}

const List<AssetStatusOption> assetStatusOptions = [
  AssetStatusOption(value: 'ordered', label: 'Ordered'),
  AssetStatusOption(value: 'on_delivery', label: 'On delivery'),
  AssetStatusOption(value: 'in_stock', label: 'In stock'),
  AssetStatusOption(value: 'in_use', label: 'In use'),
  AssetStatusOption(value: 'under_maintenance', label: 'Under Maintenance'),
  AssetStatusOption(value: 'retired', label: 'Retired'),
];

const List<String> defaultAssetCategories = [
  'All',
  'Airconditioning',
  'Audio Equipment',
  'Carpentry',
  'Electrical',
  'IT Equipment',
  'Others',
  'Plumbing',
];

String normalizeAssetStatusKey(String? status) {
  return (status ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
}

bool isValidAssetStatus(String? status) {
  final key = normalizeAssetStatusKey(status);
  return assetStatusOptions.any((option) => option.value == key);
}

String getAssetStatusLabel(String? status) {
  final key = normalizeAssetStatusKey(status);
  if (key.isEmpty) return 'In use';
  for (final option in assetStatusOptions) {
    if (option.value == key) return option.label;
  }
  return key
      .split('_')
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

IconData getAssetStatusIcon(String? status) {
  switch (normalizeAssetStatusKey(status)) {
    case 'in_use':
    case 'active':
    case 'operational':
    case 'good':
      return Icons.check_circle_outline_rounded;
    case 'in_stock':
    case 'available':
      return Icons.inventory_2_outlined;
    case 'ordered':
      return Icons.shopping_cart_outlined;
    case 'on_delivery':
    case 'transferred':
    case 'borrowed':
      return Icons.local_shipping_outlined;
    case 'under_maintenance':
    case 'maintenance':
    case 'fair':
      return Icons.build_circle_outlined;
    case 'retired':
    case 'disposed':
    case 'damaged':
    case 'condemned':
    case 'deleted':
      return Icons.archive_outlined;
    default:
      return Icons.info_outline_rounded;
  }
}

StatusBadgeColors getAssetStatusColors(
  String? status,
  AppSemanticColors semantic,
) {
  switch (normalizeAssetStatusKey(status)) {
    case 'in_stock':
    case 'available':
    case 'good':
    case 'active':
    case 'operational':
    case 'in_use':
      return semantic.success;
    case 'under_maintenance':
    case 'maintenance':
    case 'fair':
      return semantic.warning;
    case 'retired':
    case 'disposed':
    case 'damaged':
    case 'condemned':
    case 'deleted':
      return semantic.danger;
    case 'ordered':
    case 'on_delivery':
    case 'transferred':
    case 'borrowed':
    default:
      return semantic.info;
  }
}
