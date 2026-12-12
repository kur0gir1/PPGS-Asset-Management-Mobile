import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../core/widgets/unified_top_nav.dart';

/// Single-shot QR scanner used from Repair Request Step 1 to look up an asset.
class QrLookupScannerPage extends StatefulWidget {
  const QrLookupScannerPage({super.key});

  @override
  State<QrLookupScannerPage> createState() => _QrLookupScannerPageState();
}

class _QrLookupScannerPageState extends State<QrLookupScannerPage>
    with WidgetsBindingObserver {
  late final MobileScannerController _controller;
  bool _captured = false;
  bool _cameraRunning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = MobileScannerController(
      autoStart: false,
      formats: const [
        BarcodeFormat.qrCode,
        BarcodeFormat.code128,
        BarcodeFormat.code39,
        BarcodeFormat.ean13,
      ],
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_setCameraActive(true)),
    );
  }

  Future<void> _setCameraActive(bool active) async {
    if (!mounted || active == _cameraRunning) return;
    _cameraRunning = active;
    try {
      if (active) {
        await _controller.start();
      } else {
        await _controller.stop();
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_setCameraActive(state == AppLifecycleState.resumed && !_captured));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraRunning = false;
    unawaited(_controller.stop());
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_captured) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _captured = true;
        unawaited(_setCameraActive(false));
        context.pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: UnifiedTopNavBar(
        title: 'Scan Asset QR',
        subtitle: 'Point at asset or room tag',
        showBackButton: true,
        showSettings: false,
        showSyncIndicator: false,
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              final torchOn = state.torchState == TorchState.on;
              return TopNavActionButton(
                icon: torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                tooltip: torchOn ? 'Turn flash off' : 'Turn flash on',
                isActive: torchOn,
                onPressed: () => _controller.toggleTorch(),
              );
            },
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            useAppLifecycleState: false,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: semantic.card,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Camera unavailable',
                        style: TextStyle(
                          color: semantic.foreground,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error.errorDetails?.message ?? error.errorCode.message,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: semantic.mutedInk),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: () => _controller.start(),
                        child: const Text('Retry Camera'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: semantic.primary, width: 3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'Point camera at asset QR tag to autofill',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
