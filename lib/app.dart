import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'routing/app_router.dart';
import 'ui/core/app_scope.dart';
import 'ui/core/widgets/app_toast.dart';

class PpgsAssetApp extends StatefulWidget {
  const PpgsAssetApp({
    super.key,
    required this.services,
  });

  final AppServices services;

  @override
  State<PpgsAssetApp> createState() => _PpgsAssetAppState();
}

class _PpgsAssetAppState extends State<PpgsAssetApp> with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = createAppRouter(widget.services.authViewModel);
    widget.services.authViewModel.addListener(_onAuthChanged);
    unawaited(_syncInitialBind());
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSessionNoticeIfAny());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.services.authViewModel.verifySessionValidity());
    }
  }

  Future<void> _syncInitialBind() async {
    await widget.services.syncService
        .bindUser(widget.services.authViewModel.user);
    await widget.services.updateService.checkForUpdates(silent: true);
  }

  void _showSessionNoticeIfAny() {
    if (!mounted) return;
    final msg = widget.services.authViewModel.consumeSessionExpiredNoticeMessage();
    if (msg != null) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Session expired',
        message: msg,
      );
    }
  }

  void _onAuthChanged() {
    final authVm = widget.services.authViewModel;
    unawaited(widget.services.syncService.bindUser(authVm.user));
    _showSessionNoticeIfAny();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.services.authViewModel.removeListener(_onAuthChanged);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: widget.services,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.services.themeController,
          widget.services.authViewModel,
        ]),
        builder: (context, _) {
          if (widget.services.authViewModel.isBootstrapping) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: widget.services.themeController.themeMode,
              home: const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
            );
          }

          return MaterialApp.router(
            title: 'PPGS Asset Management',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: widget.services.themeController.themeMode,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
