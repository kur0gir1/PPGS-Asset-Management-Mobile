import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/user_profile.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/logout_confirm_dialog.dart';
import '../../../core/widgets/unified_top_nav.dart';
import '../../../core/widgets/update_banner.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _syncNow(BuildContext context, UserProfile user) async {
    final services = AppScope.of(context);
    if (services.syncService.isSyncing) return;

    final result = await services.syncService.syncNow(user);
    if (!context.mounted) return;

    if (result.stillOffline) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Still offline',
        message: 'Using local SQLite backup until internet returns.',
      );
    } else if (result.syncedCount > 0) {
      AppToast.show(
        context,
        type: AppToastType.success,
        title: 'Synced to Supabase',
        message:
            'Synced ${result.syncedCount} queued change${result.syncedCount == 1 ? '' : 's'}.',
      );
    } else if (result.failedCount > 0) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Sync warning',
        message:
            '${result.failedCount} queued item${result.failedCount == 1 ? '' : 's'} could not be synced.',
      );
    } else {
      AppToast.show(
        context,
        type: AppToastType.success,
        title: 'Up to date',
        message: 'Local SQLite backup is synced with Supabase.',
      );
    }
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    final updateService = AppScope.of(context).updateService;
    if (updateService.isChecking) return;

    final update = await updateService.checkForUpdates(silent: false);
    if (!context.mounted) return;

    if (update != null) {
      await showUpdateDialog(context, updateService);
    } else if (updateService.error != null) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Update check failed',
        message: updateService.error!,
      );
    } else {
      AppToast.show(
        context,
        type: AppToastType.success,
        title: 'Up to date',
        message:
            'You are running the latest version (${updateService.currentVersion}).',
      );
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirmed = await showLogoutConfirmDialog(context);
    if (!confirmed || !context.mounted) return;

    await AppScope.of(context).authViewModel.logout();
    if (!context.mounted) return;

    AppToast.show(
      context,
      type: AppToastType.logout,
      title: 'Logged out',
      message: 'You have been safely logged out.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final semantic = context.semanticColors;
    final user = services.authViewModel.user;

    return Scaffold(
      backgroundColor: semantic.background,
      appBar: const UnifiedTopNavBar(
        title: 'Settings',
        showBackButton: true,
        showSettings: false,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              children: [
                ListenableBuilder(
                  listenable: services.authViewModel,
                  builder: (context, _) {
                    final authUser = services.authViewModel.user;
                    if (authUser == null) return const SizedBox.shrink();
                    final expiresAt = services.authViewModel.sessionExpiresAt;
                    final sessionLabel = expiresAt != null
                        ? 'Session valid until ${DateFormat('MMM d, yyyy · h:mm a').format(expiresAt.toLocal())}'
                        : '7-day session active — re-login required after expiry';

                    return Column(
                      children: [
                        _SectionCard(
                          title: 'Account',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: semantic.blueTintBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: semantic.blueTintBorder,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: semantic.blueTintFg,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          authUser.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: semantic.foreground,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '@${authUser.username}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: semantic.mutedInk,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: semantic.blueTintBg,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: semantic.blueTintBorder,
                                      ),
                                    ),
                                    child: Text(
                                      formatRoleLabel(authUser.role),
                                      style: TextStyle(
                                        color: semantic.blueTintFg,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: semantic.elevatedSurface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: semantic.border),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.verified_user_outlined,
                                      size: 16,
                                      color: semantic.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        sessionLabel,
                                        style: TextStyle(
                                          color: semantic.secondaryInk,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    );
                  },
                ),

            // Appearance
            _SectionCard(
              title: 'Appearance',
              child: ListenableBuilder(
                listenable: services.themeController,
                builder: (context, _) {
                  final mode = services.themeController.themeMode;
                  const options = [
                    (
                      mode: ThemeMode.system,
                      label: 'System',
                      icon: Icons.brightness_auto_rounded,
                    ),
                    (
                      mode: ThemeMode.light,
                      label: 'Light',
                      icon: Icons.light_mode_rounded,
                    ),
                    (
                      mode: ThemeMode.dark,
                      label: 'Dark',
                      icon: Icons.dark_mode_rounded,
                    ),
                  ];

                  return Row(
                    children: [
                      for (var i = 0; i < options.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _ThemeOptionChip(
                            label: options[i].label,
                            icon: options[i].icon,
                            selected: mode == options[i].mode,
                            onTap: () => services.themeController
                                .setThemeMode(options[i].mode),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // Offline Backup & Sync
            _SectionCard(
              title: 'Offline Backup & Sync',
              child: ListenableBuilder(
                listenable: services.syncService,
                builder: (context, _) {
                  final syncService = services.syncService;
                  final pending = syncService.pendingCount;
                  final isSyncing = syncService.isSyncing;
                  final isOnline = syncService.isOnline;

                  final StatusBadgeColors badgeColors;
                  final String statusText;
                  if (isSyncing) {
                    badgeColors = semantic.info;
                    statusText = 'Syncing';
                  } else if (pending > 0) {
                    badgeColors = semantic.warning;
                    statusText = '$pending Pending';
                  } else if (!isOnline) {
                    badgeColors = semantic.warning;
                    statusText = 'Offline';
                  } else {
                    badgeColors = semantic.success;
                    statusText = 'Online';
                  }

                  final lastSyncedLabel = syncService.lastSyncedAt != null
                      ? DateFormat('MMM d, yyyy · h:mm a')
                          .format(syncService.lastSyncedAt!.toLocal())
                      : 'Not synced yet';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColors.background,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: badgeColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isSyncing)
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: badgeColors.foreground,
                                    ),
                                  )
                                else
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: badgeColors.foreground,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                const SizedBox(width: 6),
                                Text(
                                  statusText,
                                  style: TextStyle(
                                    color: badgeColors.foreground,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            child: Text(
                              'Last sync: $lastSyncedLabel',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                color: semantic.mutedInk,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: (user == null || isSyncing)
                            ? null
                            : () => _syncNow(context, user),
                        icon: isSyncing
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: semantic.onPrimary,
                                ),
                              )
                            : const Icon(Icons.sync_rounded, size: 18),
                        label: Text(
                          isSyncing ? 'Syncing...' : 'Sync with Supabase',
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // App Updates (Native) or iOS PWA Install Guide (Web)
            if (kIsWeb)
              _SectionCard(
                title: 'Install App (iOS / Web PWA)',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Install PPGS Assetory Mobile onto your iPhone or iPad Home Screen for full-screen app mode and camera access:',
                      style: TextStyle(
                        color: semantic.secondaryInk,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: semantic.blueTintBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: semantic.blueTintBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '1. Open this site in Safari on iOS.\n'
                            '2. Tap the Share button at the bottom bar.\n'
                            '3. Tap "Add to Home Screen", then tap Add.',
                            style: TextStyle(
                              color: semantic.blueTintFg,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              _SectionCard(
                title: 'App Updates',
                child: ListenableBuilder(
                  listenable: services.updateService,
                  builder: (context, _) {
                    final updateService = services.updateService;
                    final versionText = updateService.currentVersion.isNotEmpty
                        ? 'v${updateService.currentVersion}'
                        : 'Installed';

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const UpdateBanner(),
                        Text(
                          'Current version: $versionText',
                          style: TextStyle(
                            color: semantic.mutedInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: updateService.isChecking
                              ? null
                              : () => _checkForUpdates(context),
                          icon: updateService.isChecking
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(
                                  Icons.system_update_alt_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            updateService.isChecking
                                ? 'Checking for updates...'
                                : 'Check for updates',
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            const SizedBox(height: 18),

            // Logout
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: semantic.toastDanger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _handleLogout(context),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Logout'),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: semantic.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: semantic.foreground,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ThemeOptionChip extends StatelessWidget {
  const _ThemeOptionChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? semantic.primary : semantic.elevatedSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? semantic.primary : semantic.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? semantic.onPrimary : semantic.foreground,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? semantic.onPrimary : semantic.foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
