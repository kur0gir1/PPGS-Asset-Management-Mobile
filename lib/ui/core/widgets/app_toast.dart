import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';

enum AppToastType { success, assetUpdate, logout, error }

class AppToast {
  AppToast._();

  static OverlayEntry? _activeEntry;
  static Timer? _timer;

  static void show(
    BuildContext context, {
    required AppToastType type,
    required String title,
    required String message,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _timer?.cancel();
    _activeEntry?.remove();
    _activeEntry = null;

    final semantic = context.semanticColors;
    final Color backgroundColor;
    final IconData icon;

    switch (type) {
      case AppToastType.success:
        backgroundColor = semantic.toastSuccess;
        icon = Icons.check_circle_rounded;
      case AppToastType.assetUpdate:
        backgroundColor = semantic.toastAssetUpdate;
        icon = Icons.sync_rounded;
      case AppToastType.logout:
        backgroundColor = semantic.toastDanger;
        icon = Icons.logout_rounded;
      case AppToastType.error:
        backgroundColor = semantic.toastDanger;
        icon = Icons.error_outline_rounded;
    }

    final entry = OverlayEntry(
      builder: (ctx) => _FloatingTopToast(
        backgroundColor: backgroundColor,
        icon: icon,
        title: title,
        message: message,
        onDismiss: dismiss,
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _timer = Timer(duration, dismiss);
  }

  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    _activeEntry?.remove();
    _activeEntry = null;
  }
}

class _FloatingTopToast extends StatelessWidget {
  const _FloatingTopToast({
    required this.backgroundColor,
    required this.icon,
    required this.title,
    required this.message,
    required this.onDismiss,
  });

  final Color backgroundColor;
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: topPadding + 14,
      left: 16,
      right: 16,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Material(
            color: Colors.transparent,
            child: Semantics(
              liveRegion: true,
              child: GestureDetector(
                onTap: onDismiss,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2E000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(icon, color: Colors.white, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (message.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                message,
                                style: const TextStyle(
                                  color: Color(0xEBFFFFFF),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
