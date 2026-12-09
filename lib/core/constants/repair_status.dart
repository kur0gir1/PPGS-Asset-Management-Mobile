import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';

const List<String> repairStatusValues = [
  'Pending',
  'Approved',
  'Denied',
  'Waiting for Items',
  'Under Repair',
  'Fully Repaired',
  'For Replacement / Condemned',
];

String normalizeRepairStatus(String? raw) {
  final s = (raw ?? '').trim();
  if (s.isEmpty) return 'Pending';
  for (final allowed in repairStatusValues) {
    if (allowed.toLowerCase() == s.toLowerCase()) return allowed;
  }
  return 'Pending';
}

StatusBadgeColors getRepairStatusColors(
  String? status,
  AppSemanticColors semantic,
) {
  switch (normalizeRepairStatus(status)) {
    case 'Fully Repaired':
      return semantic.success;
    case 'Pending':
    case 'Waiting for Items':
    case 'Under Repair':
      return semantic.warning;
    case 'Denied':
    case 'For Replacement / Condemned':
      return semantic.danger;
    case 'Approved':
    default:
      return semantic.info;
  }
}

IconData getRepairStatusIcon(String? status) {
  switch (normalizeRepairStatus(status)) {
    case 'Fully Repaired':
      return Icons.verified_outlined;
    case 'Approved':
      return Icons.thumb_up_outlined;
    case 'Waiting for Items':
      return Icons.hourglass_bottom_rounded;
    case 'Under Repair':
      return Icons.handyman_outlined;
    case 'Denied':
    case 'For Replacement / Condemned':
      return Icons.report_problem_outlined;
    case 'Pending':
    default:
      return Icons.schedule_rounded;
  }
}
