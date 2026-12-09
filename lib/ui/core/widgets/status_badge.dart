import 'package:material_ui/material_ui.dart';
import '../../../core/constants/asset_status.dart';
import '../../../core/theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.colors,
    required this.icon,
  });

  factory StatusBadge.fromAssetStatus(
    BuildContext context,
    String? status,
  ) {
    final semantic = context.semanticColors;
    return StatusBadge(
      label: getAssetStatusLabel(status),
      colors: getAssetStatusColors(status, semantic),
      icon: getAssetStatusIcon(status),
    );
  }

  final String label;
  final StatusBadgeColors colors;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.foreground,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
