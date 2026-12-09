import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/services/update_service.dart';
import '../app_scope.dart';
import 'app_toast.dart';

class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final updateService = AppScope.of(context).updateService;
    final semantic = context.semanticColors;

    return ListenableBuilder(
      listenable: updateService,
      builder: (context, _) {
        if (!updateService.hasVisibleUpdate) {
          return const SizedBox.shrink();
        }
        final update = updateService.availableUpdate!;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: semantic.blueTintBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: semantic.blueTintBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.system_update_rounded,
                  color: semantic.blueTintFg,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Update available: ${update.tagName}',
                        style: TextStyle(
                          color: semantic.blueTintFg,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Installed: v${updateService.currentVersion}',
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () => showUpdateDialog(context, updateService),
                  child: const Text('Update'),
                ),
                IconButton(
                  tooltip: 'Dismiss update banner',
                  onPressed: updateService.dismissForSession,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: semantic.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Future<void> showUpdateDialog(
  BuildContext context,
  UpdateService updateService,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: updateService,
      builder: (context, _) {
        final semantic = context.semanticColors;
        final update = updateService.availableUpdate;
        if (update == null) {
          return const SizedBox.shrink();
        }
        final isAndroidApk =
            !kIsWeb && Platform.isAndroid && update.apkDownloadUrl != null;
        final sizeMb = update.apkSizeBytes != null
            ? ' (${(update.apkSizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB)'
            : '';

        return AlertDialog(
          backgroundColor: semantic.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: semantic.divider),
          ),
          title: Text(
            'App Update ${update.tagName}',
            style: TextStyle(
              color: semantic.foreground,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380, maxHeight: 320),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Current: v${updateService.currentVersion} → Latest: ${update.tagName}$sizeMb',
                    style: TextStyle(
                      color: semantic.blueTintFg,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (update.releaseNotes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      update.releaseNotes,
                      style: TextStyle(
                        color: semantic.secondaryInk,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (updateService.isDownloading) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: updateService.downloadProgress,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      updateService.downloadProgress != null
                          ? 'Downloading ${(updateService.downloadProgress! * 100).round()}%...'
                          : 'Downloading update...',
                      style: TextStyle(
                        color: semantic.mutedInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (updateService.error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      updateService.error!,
                      style: TextStyle(
                        color: semantic.danger.foreground,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: updateService.isDownloading
                  ? null
                  : () => Navigator.of(ctx).pop(),
              child: const Text('Later'),
            ),
            if (isAndroidApk)
              TextButton(
                onPressed: updateService.isDownloading
                    ? null
                    : () => updateService.openReleasePage(),
                child: const Text('Browser'),
              ),
            FilledButton(
              onPressed: updateService.isDownloading
                  ? null
                  : () async {
                      final res =
                          await updateService.downloadAndInstallUpdate();
                      if (!ctx.mounted) return;
                      if (res.started) {
                        Navigator.of(ctx).pop();
                      } else if (res.error != null) {
                        AppToast.show(
                          ctx,
                          type: AppToastType.error,
                          title: 'Update failed',
                          message: res.error!,
                        );
                      }
                    },
              child: Text(isAndroidApk ? 'Download & Install' : 'Open Release'),
            ),
          ],
        );
      },
    ),
  );
}

class CheckUpdatesFooterButton extends StatelessWidget {
  const CheckUpdatesFooterButton({super.key});

  @override
  Widget build(BuildContext context) {
    final updateService = AppScope.of(context).updateService;
    final semantic = context.semanticColors;

    return ListenableBuilder(
      listenable: updateService,
      builder: (context, _) {
        final versionText = updateService.currentVersion.isNotEmpty
            ? 'v${updateService.currentVersion}'
            : 'App Version';
        return Center(
          child: TextButton.icon(
            onPressed: updateService.isChecking
                ? null
                : () async {
                    final update =
                        await updateService.checkForUpdates(silent: false);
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
                  },
            icon: updateService.isChecking
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.system_update_alt_rounded,
                    size: 16,
                    color: semantic.mutedInk,
                  ),
            label: Text(
              updateService.isChecking
                  ? 'Checking for updates...'
                  : 'Check for updates ($versionText)',
              style: TextStyle(
                color: semantic.mutedInk,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }
}
