import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/roles.dart';
import '../../../core/theme/app_colors.dart';
import '../app_scope.dart';
import 'settings_button.dart';

class TopNavActionButton extends StatelessWidget {
  const TopNavActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isActive = false,
    this.badgeText,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool isActive;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final bgColor = isActive ? semantic.blueTintBg : semantic.card;
    final borderColor = isActive ? semantic.primary : semantic.border;
    final fgColor = isActive ? semantic.primary : semantic.foreground;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: fgColor),
                if (badgeText != null && badgeText!.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Text(
                    badgeText!,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class UnifiedTopNavBar extends StatelessWidget implements PreferredSizeWidget {
  const UnifiedTopNavBar({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.showSettings = true,
    this.showRoleBadge = true,
    this.showSyncIndicator = true,
    this.actions = const [],
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final bool showBackButton;
  final bool showSettings;
  final bool showRoleBadge;
  final bool showSyncIndicator;
  final List<Widget> actions;
  final VoidCallback? onBack;

  static const double barHeight = 64;

  @override
  Size get preferredSize => const Size.fromHeight(barHeight);

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final services = AppScope.of(context);

    final showSyncLabel =
        MediaQuery.sizeOf(context).width >= 400 || actions.isEmpty;

    return Material(
      color: semantic.card,
      child: Container(
        decoration: BoxDecoration(
          color: semantic.card,
          border: Border(
            bottom: BorderSide(color: semantic.border, width: 1),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: barHeight,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      services.authViewModel,
                      services.syncService,
                    ]),
                    builder: (context, _) {
                      final user = services.authViewModel.user;
                      final sync = services.syncService;

                      return Row(
                        children: [
                          if (showBackButton)
                            TopNavActionButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Back',
                              onPressed: onBack ??
                                  () {
                                    if (context.canPop()) {
                                      context.pop();
                                    } else {
                                      context.go(
                                        services.authViewModel.defaultHomeRoute,
                                      );
                                    }
                                  },
                            )
                          else
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: semantic.blueTintBg,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: semantic.primary.withValues(alpha: 0.25),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.asset(
                                'assets/images/icon.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: semantic.foreground,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                if (subtitle != null &&
                                    subtitle!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 1),
                                  Text(
                                    subtitle!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: semantic.mutedInk,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ] else if (showRoleBadge && user != null) ...[
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: semantic.blueTintBg,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          formatRoleLabel(user.role),
                                          style: TextStyle(
                                            color: semantic.primary,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          isRoomScopedRole(user.role)
                                              ? '${user.roomIds.length} assigned room${user.roomIds.length == 1 ? '' : 's'}'
                                              : '@${user.username}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: semantic.mutedInk,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (showSyncIndicator && !showBackButton) ...[
                            const SizedBox(width: 8),
                            _SyncStatusPill(
                              isOnline: sync.isOnline,
                              isSyncing: sync.isSyncing,
                              pendingCount: sync.pendingCount,
                              compact: !showSyncLabel,
                            ),
                          ],
                          for (final action in actions) ...[
                            const SizedBox(width: 8),
                            action,
                          ],
                          if (showSettings) ...[
                            const SizedBox(width: 8),
                            const SettingsButton(),
                          ],
                        ],
                      );
                    },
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

class _SyncStatusPill extends StatelessWidget {
  const _SyncStatusPill({
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
    this.compact = false,
  });

  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final dotColor = isSyncing
        ? semantic.warning.foreground
        : (isOnline ? semantic.success.foreground : semantic.danger.foreground);
    final label = isSyncing
        ? 'Syncing'
        : (!isOnline
            ? 'Offline'
            : (pendingCount > 0 ? '$pendingCount queued' : 'Live'));

    return Tooltip(
      message: isSyncing
          ? 'Syncing offline changes'
          : (isOnline ? 'Connected to server' : 'Offline mode'),
      child: Container(
        height: 30,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 9),
        decoration: BoxDecoration(
          color: semantic.elevatedSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: semantic.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: semantic.foreground,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
