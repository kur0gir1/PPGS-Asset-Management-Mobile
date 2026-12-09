import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/asset.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';
import '../view_models/scanner_view_model.dart';
import 'room_inventory_sheet.dart';
import 'scanned_asset_sheet.dart';

bool shouldScannerCameraRun({
  required String currentPath,
  required bool isRoomDeepLink,
  required bool appResumed,
  required bool modalOpen,
}) {
  if (!appResumed || modalOpen) return false;
  return isRoomDeepLink
      ? currentPath.startsWith('/room/')
      : currentPath == '/scanner';
}

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    this.initialRoomId,
  });

  final int? initialRoomId;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver {
  ScannerViewModel? _vm;
  late final MobileScannerController _scannerController;
  GoRouter? _router;
  bool _modalOpen = false;
  bool _appResumed = true;
  bool _cameraRunning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scannerController = MobileScannerController(
      autoStart: false,
      formats: const [
        BarcodeFormat.qrCode,
        BarcodeFormat.code128,
        BarcodeFormat.code39,
        BarcodeFormat.ean13,
        BarcodeFormat.pdf417,
      ],
      detectionSpeed: DetectionSpeed.normal,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.of(context);
    if (!identical(_router, router)) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router;
      _router!.routerDelegate.addListener(_onRouteChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncCameraState());
    }
    if (_vm == null) {
      final services = AppScope.of(context);
      _vm = ScannerViewModel(
        assetRepository: services.assetRepository,
        pdfReportService: services.pdfReportService,
      );
      if (widget.initialRoomId != null && widget.initialRoomId! > 0) {
        final user = services.authViewModel.user;
        if (user != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            final res = await _vm!.loadRoomById(widget.initialRoomId!, user);
            if (!mounted) return;
            if (res.openModal) {
              _openResultModal();
            } else if (res.error != null) {
              AppToast.show(
                context,
                type: AppToastType.error,
                title: 'Room load error',
                message: res.error!,
              );
            }
          });
        }
      }
    }
  }

  void _onRouteChanged() {
    unawaited(_syncCameraState());
  }

  Future<void> _syncCameraState() async {
    if (!mounted || _router == null) return;
    final currentPath = _router!.routerDelegate.currentConfiguration.uri.path;
    final shouldRun = shouldScannerCameraRun(
      currentPath: currentPath,
      isRoomDeepLink: widget.initialRoomId != null,
      appResumed: _appResumed,
      modalOpen: _modalOpen,
    );
    if (shouldRun == _cameraRunning) return;
    _cameraRunning = shouldRun;
    try {
      if (shouldRun) {
        await _scannerController.start();
      } else {
        await _scannerController.stop();
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    unawaited(_syncCameraState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _cameraRunning = false;
    unawaited(_scannerController.stop());
    _scannerController.dispose();
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final vm = _vm;
    final user = AppScope.of(context).authViewModel.user;
    if (vm == null || user == null || vm.scanLocked || _modalOpen) return;

    String? rawValue;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        rawValue = value;
        break;
      }
    }
    if (rawValue == null) return;

    final result = await vm.handleScannedCode(rawValue, user);
    if (!mounted) return;

    if (result.openModal) {
      _openResultModal();
    } else if (result.error != null) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Scan error',
        message: result.error!,
      );
    }
  }

  Future<void> _openResultModal() async {
    if (_modalOpen) return;
    _modalOpen = true;
    unawaited(_syncCameraState());
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.semanticColors.background,
      builder: (sheetCtx) {
        return FractionallySizedBox(
          heightFactor: 0.95,
          child: ListenableBuilder(
            listenable: _vm!,
            builder: (context, _) {
              final semantic = context.semanticColors;
              final foundAsset = _vm!.foundAsset;
              final roomSummary = _vm!.roomSummary;

              return Scaffold(
                backgroundColor: semantic.background,
                appBar: AppBar(
                  automaticallyImplyLeading: false,
                  titleSpacing: 16,
                  title: (foundAsset != null && roomSummary != null)
                      ? InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _vm!.returnToRoomInventory,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: semantic.blueTintBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: semantic.blueTintBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chevron_left_rounded,
                                  size: 18,
                                  color: semantic.blueTintFg,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Back to Room Inventory',
                                  style: TextStyle(
                                    color: semantic.blueTintFg,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Text(
                          foundAsset != null
                              ? 'Scanned Asset Details'
                              : 'Room Inventory: ${roomSummary?.roomName ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                  actions: [
                    IconButton(
                      tooltip: 'Close and scan another',
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                body: foundAsset != null
                    ? ScannedAssetSheet(
                        viewModel: _vm!,
                        onSaveStatus: _handleSaveStatus,
                        onExportPdf: _handleExportPdf,
                        onRescan: () => Navigator.of(sheetCtx).pop(),
                      )
                    : (roomSummary != null
                        ? RoomInventorySheet(
                            viewModel: _vm!,
                            onSaveStatus: _handleSaveStatus,
                            onClose: () => Navigator.of(sheetCtx).pop(),
                          )
                        : const SizedBox.shrink()),
              );
            },
          ),
        );
      },
    );
    _modalOpen = false;
    _vm?.resetScan();
    unawaited(_syncCameraState());
  }

  Future<void> _handleSaveStatus(Asset asset, String newStatus) async {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    if (user == null) return;
    final res = await _vm!.saveStatus(
      asset: asset,
      newStatus: newStatus,
      user: user,
    );
    if (!mounted) return;
    if (res.success && res.updated != null) {
      await services.syncService.refreshStatus(user);
      if (!mounted) return;
      AppToast.show(
        context,
        type: AppToastType.assetUpdate,
        title: res.queuedOffline ? 'Saved offline' : 'Status updated',
        message: res.queuedOffline
            ? '${res.updated!.displayName} queued as ${getAssetStatusLabel(res.updated!.status)}. Will sync when online.'
            : '${res.updated!.displayName} is now ${getAssetStatusLabel(res.updated!.status)}.',
      );
    } else if (res.error != null) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Update failed',
        message: res.error!,
      );
    }
  }

  Future<void> _handleExportPdf() async {
    final err = await _vm!.exportFoundAssetPdf();
    if (!mounted) return;
    if (err != null) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'PDF export failed',
        message: err,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final vm = _vm!;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            useAppLifecycleState: false,
            onDetect: _onDetect,
            errorBuilder: (context, error) {
              return _CameraErrorFallback(
                error: error,
                onRetry: () => _scannerController.start(),
              );
            },
          ),

          // Top bar
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xAD000000),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x38FFFFFF)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 10,
                            color: Color(0xFF34C759),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'PPGS QR SCANNER',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ValueListenableBuilder<MobileScannerState>(
                      valueListenable: _scannerController,
                      builder: (context, state, _) {
                        final torchOn = state.torchState == TorchState.on;
                        return IconButton.filled(
                          tooltip: torchOn
                              ? 'Turn flashlight off'
                              : 'Turn flashlight on',
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xAD000000),
                            foregroundColor:
                                torchOn ? const Color(0xFFFFD60A) : Colors.white,
                          ),
                          onPressed: () => _scannerController.toggleTorch(),
                          icon: Icon(
                            torchOn
                                ? Icons.flash_on_rounded
                                : Icons.flash_off_rounded,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Viewfinder Overlay
          ListenableBuilder(
            listenable: vm,
            builder: (context, _) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 268,
                        height: 268,
                        child: Stack(
                          children: [
                            _CornerBrackets(color: semantic.primary),
                            Center(
                              child: vm.isLoading
                                  ? const CircularProgressIndicator(
                                      color: Colors.white,
                                    )
                                  : Container(
                                      width: 220,
                                      height: 2,
                                      color: const Color(0xFFFF3B30),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x99000000),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Text(
                          'Point at Asset or Room QR Code',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (vm.scanLocked && !vm.isLoading) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: vm.resetScan,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Tap to Scan Another QR'),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x73000000),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Scans web QR codes, printed tag stickers & room inventory sheets',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CameraErrorFallback extends StatelessWidget {
  const _CameraErrorFallback({
    required this.error,
    required this.onRetry,
  });

  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final isDenied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: semantic.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: semantic.divider),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Image.asset(
                      'assets/images/lccb-logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isDenied
                        ? 'Enable Camera Access'
                        : 'Camera Unavailable',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: semantic.foreground,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isDenied
                        ? 'Allow PPGS Asset Mobile to scan QR codes from the web dashboard and printed asset tags in your device settings.'
                        : error.errorDetails?.message ?? error.errorCode.message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: semantic.mutedInk,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onRetry,
                      child: const Text('Retry Camera'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerBrackets extends StatelessWidget {
  const _CornerBrackets({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    const size = 32.0;
    const width = 4.0;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: color, width: width),
                left: BorderSide(color: color, width: width),
              ),
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(12)),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: color, width: width),
                right: BorderSide(color: color, width: width),
              ),
              borderRadius:
                  const BorderRadius.only(topRight: Radius.circular(12)),
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: color, width: width),
                left: BorderSide(color: color, width: width),
              ),
              borderRadius:
                  const BorderRadius.only(bottomLeft: Radius.circular(12)),
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: color, width: width),
                right: BorderSide(color: color, width: width),
              ),
              borderRadius:
                  const BorderRadius.only(bottomRight: Radius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }
}
