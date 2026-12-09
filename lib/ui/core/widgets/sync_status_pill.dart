import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../app_scope.dart';
import 'app_toast.dart';

class SyncStatusPill extends StatelessWidget {
  const SyncStatusPill({
    super.key,
    this.fallbackOnline,
    this.onSyncCompleted,
  });

  final bool? fallbackOnline;
  final VoidCallback? onSyncCompleted;

  Future<void> _triggerSync(BuildContext context) async {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    if (user == null || services.syncService.isSyncing) return;

    final result = await services.syncService.syncNow(user);
    if (!context.mounted) return;
    onSyncCompleted?.call();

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
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final syncService = services.syncService;
    final semantic = context.semanticColors;

    return ListenableBuilder(
      listenable: syncService,
      builder: (context, _) {
        final isSyncing = syncService.isSyncing;
        final pending = syncService.pendingCount;
        final online = fallbackOnline ?? syncService.isOnline;

        final StatusBadgeColors colors;
        final String label;
        if (isSyncing) {
          colors = semantic.info;
          label = 'Syncing';
        } else if (pending > 0) {
          colors = semantic.warning;
          label = '$pending Pending';
        } else if (!online) {
          colors = semantic.warning;
          label = 'Offline';
        } else {
          colors = semantic.success;
          label = 'Online';
        }

        return Tooltip(
          message: pending > 0
              ? 'Tap to sync $pending queued change${pending == 1 ? '' : 's'}'
              : 'Tap to sync with Supabase',
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => _triggerSync(context),
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.border),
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
                        color: colors.foreground,
                      ),
                    )
                  else
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.foreground,
                        shape: BoxShape.circle,
                      ),
                    ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: colors.foreground,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
