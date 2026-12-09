import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';

Future<bool> showLogoutConfirmDialog(BuildContext context) async {
  final semantic = context.semanticColors;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: semantic.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: semantic.divider),
      ),
      contentPadding: const EdgeInsets.all(24),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: semantic.danger.background,
              shape: BoxShape.circle,
              border: Border.all(color: semantic.danger.border),
            ),
            child: Icon(
              Icons.logout_rounded,
              color: semantic.danger.foreground,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Log out',
            style: TextStyle(
              color: semantic.foreground,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Are you sure you want to logout?',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: semantic.mutedInk,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: semantic.toastDanger,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Logout'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return result == true;
}
