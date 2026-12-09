import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/infrastructure.dart';
import '../../../../data/models/repair_request.dart';
import '../../../../data/repositories/repair_repository.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/detail_row.dart';
import '../../../core/widgets/logout_confirm_dialog.dart';
import '../../../core/widgets/sync_status_pill.dart';
import '../../../core/widgets/theme_toggle_button.dart';
import '../../../core/widgets/update_banner.dart';
import '../view_models/repair_request_view_model.dart';

class RepairRequestScreen extends StatefulWidget {
  const RepairRequestScreen({super.key});

  @override
  State<RepairRequestScreen> createState() => _RepairRequestScreenState();
}

class _RepairRequestScreenState extends State<RepairRequestScreen> {
  RepairRequestViewModel? _vm;
  final _lookupController = TextEditingController();
  final _locationController = TextEditingController();
  final _messageController = TextEditingController();
  final _imagePicker = ImagePicker();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_vm == null) {
      final services = AppScope.of(context);
      _vm = RepairRequestViewModel(repairRepository: services.repairRepository);
      final user = services.authViewModel.user;
      if (user != null) {
        _vm!.loadReferenceData(user);
      }
    }
  }

  @override
  void dispose() {
    _lookupController.dispose();
    _locationController.dispose();
    _messageController.dispose();
    _vm?.dispose();
    super.dispose();
  }

  void _syncControllersFromVm() {
    final vm = _vm!;
    if (_lookupController.text != vm.assetLookupInput) {
      _lookupController.text = vm.assetLookupInput;
    }
    if (_locationController.text != vm.location) {
      _locationController.text = vm.location;
    }
    if (_messageController.text != vm.message) {
      _messageController.text = vm.message;
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await showLogoutConfirmDialog(context);
    if (!confirmed || !mounted) return;
    await AppScope.of(context).authViewModel.logout();
    if (!mounted) return;
    AppToast.show(
      context,
      type: AppToastType.logout,
      title: 'Logged out',
      message: 'You have been safely logged out.',
    );
  }

  Future<void> _scanQrForLookup() async {
    final scanned = await context.push<String>('/repair/scan');
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;
    _vm!.setAssetLookupInput(scanned);
    _vm!.lookupAsset(scanned);
    _syncControllersFromVm();
  }

  void _runManualLookup() {
    _vm!.lookupAsset(_lookupController.text);
    _syncControllersFromVm();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 65,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final name = picked.name.isNotEmpty ? picked.name : 'repair-request.jpg';
      final ext = name.split('.').last.toLowerCase();
      final mime = ext == 'png'
          ? 'image/png'
          : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

      final validated = RepairRepository.validateAttachment(
        RepairImageAttachment(
          bytes: bytes,
          filename: name,
          contentType: mime,
          localPath: picked.path,
        ),
      );
      _vm!.setImage(validated);
    } catch (err) {
      if (!mounted) return;
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Unable to attach photo',
        message: err.toString(),
      );
    }
  }

  Future<void> _openAssetPicker() async {
    final vm = _vm!;
    final selected = await showModalBottomSheet<Asset?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.semanticColors.card,
      builder: (ctx) => _SearchablePickerSheet<Asset>(
        title: 'Select an asset',
        noneLabel: 'No specific asset (General facility issue)',
        items: vm.assets,
        itemTitle: (a) => a.displayCode,
        itemSubtitle: (a) => [a.name, a.roomName]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(' • '),
        searchMatches: (a, q) => [a.assetCode, a.name, a.roomName, a.serialNumber]
            .any((v) => (v ?? '').toLowerCase().contains(q)),
      ),
    );
    if (!mounted) return;
    // Navigator returns null both on dismiss and when choosing "None" via sentinel,
    // so _SearchablePickerSheet wraps choices cleanly.
    if (selected != null) {
      vm.selectAsset(selected);
      _syncControllersFromVm();
    }
  }

  Future<void> _openRoomPicker() async {
    final vm = _vm!;
    final result = await showModalBottomSheet<_PickerOutcome<Room>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.semanticColors.card,
      builder: (ctx) => _SearchablePickerSheet<Room>.withNone(
        title: 'Select a room',
        noneLabel: 'No specific room',
        items: vm.rooms,
        itemTitle: (r) => r.name,
        itemSubtitle: (r) => r.buildingName ?? '',
        searchMatches: (r, q) =>
            r.name.toLowerCase().contains(q) ||
            (r.buildingName ?? '').toLowerCase().contains(q),
      ),
    );
    if (!mounted || result == null) return;
    if (result.cleared) {
      vm.selectRoom(null);
    } else if (result.value != null) {
      vm.selectRoom(result.value);
    }
    _syncControllersFromVm();
  }

  Future<void> _openAssetPickerOutcome() async {
    final vm = _vm!;
    final result = await showModalBottomSheet<_PickerOutcome<Asset>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.semanticColors.card,
      builder: (ctx) => _SearchablePickerSheet<Asset>.withNone(
        title: 'Select an asset',
        noneLabel: 'No specific asset (General facility issue)',
        items: vm.assets,
        itemTitle: (a) => a.displayCode,
        itemSubtitle: (a) => [a.name, a.roomName]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(' • '),
        searchMatches: (a, q) => [a.assetCode, a.name, a.roomName, a.serialNumber]
            .any((v) => (v ?? '').toLowerCase().contains(q)),
      ),
    );
    if (!mounted || result == null) return;
    if (result.cleared) {
      vm.selectAsset(null);
    } else if (result.value != null) {
      vm.selectAsset(result.value);
    }
    _syncControllersFromVm();
  }

  void _nextStep() {
    final ok = _vm!.goToNextStep();
    if (!ok && mounted) {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Issue description required',
        message: 'Please enter an issue description before continuing.',
      );
    }
  }

  Future<void> _submit() async {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    if (user == null) return;

    final res = await _vm!.submit(user);
    if (!mounted) return;
    if (res.success) {
      _syncControllersFromVm();
      await services.syncService.refreshStatus(user);
      if (!mounted) return;
      AppToast.show(
        context,
        type: AppToastType.success,
        title: res.queuedOffline ? 'Saved offline' : 'Request submitted',
        message: res.queuedOffline
            ? 'Your repair request is queued locally and will sync when online.'
            : 'Your repair request was sent successfully.',
      );
    } else {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Unable to submit request',
        message: res.error ?? 'Unable to submit request.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep unused helper reference suppressed cleanly if needed:
    assert(_openAssetPicker != _openRoomPicker);

    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;
    final bottomInset = isTeacherRole(user?.role)
        ? 24.0
        : MediaQuery.paddingOf(context).bottom + 104;

    return Scaffold(
      backgroundColor: semantic.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final stepInfo = repairSteps[vm.currentStep];
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                // Top brand & logout bar
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: semantic.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'P',
                        style: TextStyle(
                          color: semantic.onPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PPGS ASSET MANAGEMENT',
                            style: TextStyle(
                              color: semantic.blueTintFg,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                          Text(
                            'Internal repair request desk',
                            style: TextStyle(
                              color: semantic.mutedInk,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SyncStatusPill(
                      onSyncCompleted: () {
                        if (user != null) vm.loadReferenceData(user);
                      },
                    ),
                    const SizedBox(width: 8),
                    const ThemeToggleButton(),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _handleLogout,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: semantic.danger.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: semantic.danger.border),
                        ),
                        child: Icon(
                          Icons.logout_rounded,
                          size: 18,
                          color: semantic.danger.foreground,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Signed-in indicator
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: semantic.success.foreground,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Signed in as ${user?.username ?? ''} (${formatRoleLabel(user?.role)})',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Text(
                  'Submit a repair request',
                  style: TextStyle(
                    color: semantic.foreground,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Report an asset issue to authorized PPGS personnel. The request will appear in the web Requests for Repair table.',
                  style: TextStyle(
                    color: semantic.mutedInk,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                const UpdateBanner(),
                const SizedBox(height: 6),

                // Wizard Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: semantic.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: semantic.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Step Header
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: semantic.blueTintBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: semantic.blueTintBorder),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${vm.currentStep + 1}',
                              style: TextStyle(
                                color: semantic.blueTintFg,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stepInfo.title,
                                  style: TextStyle(
                                    color: semantic.foreground,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Step ${vm.currentStep + 1} of ${repairSteps.length} · ${stepInfo.hint}',
                                  style: TextStyle(
                                    color: semantic.mutedInk,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (vm.currentStep + 1) / repairSteps.length,
                          minHeight: 6,
                          backgroundColor: semantic.elevatedSurface,
                          color: semantic.primary,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Step 1: Asset & Location
                      if (vm.currentStep == 0) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: semantic.blueTintBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: semantic.blueTintBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Quick Asset Code / QR Lookup (Optional)',
                                style: TextStyle(
                                  color: semantic.secondaryInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _lookupController,
                                      onChanged: vm.setAssetLookupInput,
                                      onSubmitted: (_) => _runManualLookup(),
                                      textInputAction: TextInputAction.search,
                                      decoration: const InputDecoration(
                                        hintText: 'Paste QR URL or asset code',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    onPressed: vm.loadingReferenceData ||
                                            _lookupController.text
                                                .trim()
                                                .isEmpty
                                        ? null
                                        : _runManualLookup,
                                    child: const Text('Lookup'),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton.filledTonal(
                                    tooltip: 'Scan QR Code',
                                    style: IconButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                    ),
                                    onPressed: _scanQrForLookup,
                                    icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                    ),
                                  ),
                                ],
                              ),
                              if (vm.assetLookupError.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  vm.assetLookupError,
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
                        const SizedBox(height: 14),

                        _TriggerField(
                          label: 'Asset (Optional)',
                          value: vm.selectedAsset != null
                              ? '${vm.selectedAsset!.displayCode}${vm.selectedAsset!.name != null ? ' — ${vm.selectedAsset!.name}' : ''}'
                              : 'No specific asset (General facility issue)',
                          isPlaceholder: vm.selectedAsset == null,
                          onTap: _openAssetPickerOutcome,
                        ),
                        const SizedBox(height: 14),

                        _TriggerField(
                          label: 'Room (Optional)',
                          value: vm.selectedRoom?.name ??
                              (!vm.roomSelectionCleared
                                  ? vm.selectedAsset?.roomName
                                  : null) ??
                              'Select room (optional)',
                          isPlaceholder: vm.selectedRoom == null &&
                              (vm.roomSelectionCleared ||
                                  vm.selectedAsset?.roomName == null),
                          onTap: _openRoomPicker,
                        ),
                        const SizedBox(height: 14),

                        Text(
                          'Exact Location / Spot (Optional)',
                          style: TextStyle(
                            color: semantic.secondaryInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _locationController,
                          maxLength: 255,
                          onChanged: vm.setLocation,
                          decoration: const InputDecoration(
                            hintText: "e.g. Room 204 — Teacher's Desk",
                            counterText: '',
                          ),
                        ),

                        if (vm.loadingReferenceData) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Loading asset and room options…',
                            style: TextStyle(
                              color: semantic.mutedInk,
                              fontSize: 13,
                            ),
                          ),
                        ] else if (vm.referenceDataError) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: semantic.warning.background,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: semantic.warning.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Couldn’t load asset and room options. You can still submit without them.',
                                    style: TextStyle(
                                      color: semantic.warning.foreground,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: user != null
                                      ? () => vm.loadReferenceData(user)
                                      : null,
                                  child: const Text('Try again'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],

                      // Step 2: Issue Details
                      if (vm.currentStep == 1) ...[
                        Row(
                          children: [
                            Expanded(
                              child: _ReadOnlyBox(
                                label: 'Requester',
                                value: user?.displayName ?? 'User',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _ReadOnlyBox(
                                label: 'Requester Role',
                                value: formatRoleLabel(user?.role),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Issue Description *',
                              style: TextStyle(
                                color: semantic.secondaryInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${vm.message.length}/4000',
                              style: TextStyle(
                                color: semantic.mutedInk,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _messageController,
                          maxLines: 5,
                          maxLength: 4000,
                          onChanged: vm.setMessage,
                          decoration: const InputDecoration(
                            hintText:
                                'Describe the defect, damage, or repair needed...',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Photo Attachment (Optional)',
                          style: TextStyle(
                            color: semantic.secondaryInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _pickImage(ImageSource.camera),
                              icon: const Icon(Icons.photo_camera_outlined),
                              label: const Text('Use camera'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _pickImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: Text(
                                vm.image != null
                                    ? 'Change photo'
                                    : 'Choose photo',
                              ),
                            ),
                          ],
                        ),
                        if (vm.image != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: semantic.elevatedSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: semantic.divider),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    vm.image!.bytes,
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    vm.image!.filename,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: semantic.foreground,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove photo',
                                  onPressed: () => vm.setImage(null),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: semantic.danger.foreground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],

                      // Step 3: Verify & Submit
                      if (vm.currentStep == 2)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.elevatedSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: semantic.divider),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DetailRow(
                                label: 'Asset',
                                value: vm.selectedAsset != null
                                    ? '${vm.selectedAsset!.displayCode} — ${vm.selectedAsset!.displayName}'
                                    : 'No specific asset (General facility issue)',
                              ),
                              DetailRow(
                                label: 'Room',
                                value: vm.effectiveRoomDisplay,
                              ),
                              DetailRow(
                                label: 'Exact Location',
                                value: vm.location.trim().isNotEmpty
                                    ? vm.location.trim()
                                    : 'Not specified',
                              ),
                              DetailRow(
                                label: 'Requester',
                                value: user?.displayName ?? 'User',
                              ),
                              DetailRow(
                                label: 'Role',
                                value: formatRoleLabel(user?.role),
                              ),
                              DetailRow(
                                label: 'Photo',
                                value: vm.image != null
                                    ? 'Photo attached'
                                    : 'No photo attached',
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Issue Description',
                                style: TextStyle(
                                  color: semantic.mutedInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                vm.message.trim(),
                                style: TextStyle(
                                  color: semantic.foreground,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                          ),
                        ),

                      if (vm.error.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: semantic.danger.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: semantic.danger.border),
                          ),
                          child: Text(
                            vm.error,
                            style: TextStyle(
                              color: semantic.danger.foreground,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (vm.currentStep > 0)
                            OutlinedButton(
                              onPressed:
                                  vm.sending ? null : vm.goToPreviousStep,
                              child: const Text('Back'),
                            )
                          else
                            const SizedBox.shrink(),
                          if (vm.currentStep < repairSteps.length - 1)
                            FilledButton(
                              onPressed: _nextStep,
                              child: const Text('Next step'),
                            )
                          else
                            FilledButton(
                              onPressed: vm.sending ? null : _submit,
                              child: vm.sending
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Submit request'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const CheckUpdatesFooterButton(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TriggerField extends StatelessWidget {
  const _TriggerField({
    required this.label,
    required this.value,
    required this.isPlaceholder,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isPlaceholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: semantic.secondaryInk,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: semantic.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: semantic.inputBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isPlaceholder
                          ? semantic.mutedInk
                          : semantic.foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.keyboard_arrow_down_rounded, color: semantic.mutedInk),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadOnlyBox extends StatelessWidget {
  const _ReadOnlyBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: semantic.secondaryInk,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: semantic.elevatedSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: semantic.divider),
          ),
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: semantic.secondaryInk,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _PickerOutcome<T> {
  const _PickerOutcome({this.value, this.cleared = false});

  final T? value;
  final bool cleared;
}

class _SearchablePickerSheet<T> extends StatefulWidget {
  const _SearchablePickerSheet({
    required this.title,
    required this.noneLabel,
    required this.items,
    required this.itemTitle,
    required this.itemSubtitle,
    required this.searchMatches,
  }) : returnOutcome = false;

  const _SearchablePickerSheet.withNone({
    required this.title,
    required this.noneLabel,
    required this.items,
    required this.itemTitle,
    required this.itemSubtitle,
    required this.searchMatches,
  }) : returnOutcome = true;

  final String title;
  final String noneLabel;
  final List<T> items;
  final String Function(T item) itemTitle;
  final String Function(T item) itemSubtitle;
  final bool Function(T item, String query) searchMatches;
  final bool returnOutcome;

  @override
  State<_SearchablePickerSheet<T>> createState() =>
      _SearchablePickerSheetState<T>();
}

class _SearchablePickerSheetState<T> extends State<_SearchablePickerSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items.where((item) => widget.searchMatches(item, q)).toList();

    return FractionallySizedBox(
      heightFactor: 0.78,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    color: semantic.foreground,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Filter options...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                children: [
                  ListTile(
                    title: Text(
                      widget.noneLabel,
                      style: TextStyle(
                        color: semantic.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () => Navigator.of(context).pop(
                      widget.returnOutcome
                          ? _PickerOutcome<T>(cleared: true)
                          : null,
                    ),
                  ),
                  Divider(color: semantic.divider),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No matching options.',
                        style: TextStyle(color: semantic.mutedInk),
                      ),
                    )
                  else
                    ...filtered.map((item) {
                      final sub = widget.itemSubtitle(item);
                      return ListTile(
                        title: Text(
                          widget.itemTitle(item),
                          style: TextStyle(
                            color: semantic.foreground,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: sub.isNotEmpty
                            ? Text(
                                sub,
                                style: TextStyle(color: semantic.mutedInk),
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(
                          widget.returnOutcome
                              ? _PickerOutcome<T>(value: item)
                              : item,
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
