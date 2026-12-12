import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/warranty_utils.dart';
import '../../../../data/models/user_profile.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/detail_row.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/unified_top_nav.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/asset_detail_view_model.dart';

class AssetDetailScreen extends StatefulWidget {
  const AssetDetailScreen({
    super.key,
    required this.assetIdOrCode,
  });

  final String assetIdOrCode;

  @override
  State<AssetDetailScreen> createState() => _AssetDetailScreenState();
}

class _AssetDetailScreenState extends State<AssetDetailScreen> {
  AssetDetailViewModel? _vm;
  AuthViewModel? _authVm;
  String _boundUserScopeKey = '';

  String _scopeKeyFor(UserProfile? user) {
    if (user == null) return '';
    return '${user.id}:${normalizeRole(user.role)}:${user.roomIds.join(',')}';
  }

  void _onAuthChanged() {
    final user = _authVm?.user;
    final nextKey = _scopeKeyFor(user);
    if (nextKey == _boundUserScopeKey) return;
    _boundUserScopeKey = nextKey;
    if (user != null) {
      _vm?.load(Uri.decodeComponent(widget.assetIdOrCode), user);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_authVm != services.authViewModel) {
      _authVm?.removeListener(_onAuthChanged);
      _authVm = services.authViewModel;
      _authVm!.addListener(_onAuthChanged);
    }
    if (_vm == null) {
      _vm = AssetDetailViewModel(
        assetRepository: services.assetRepository,
        pdfReportService: services.pdfReportService,
      );
      final user = services.authViewModel.user;
      _boundUserScopeKey = _scopeKeyFor(user);
      if (user != null) {
        _vm!.load(Uri.decodeComponent(widget.assetIdOrCode), user);
      }
    } else {
      _onAuthChanged();
    }
  }

  @override
  void dispose() {
    _authVm?.removeListener(_onAuthChanged);
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final user = AppScope.of(context).authViewModel.user;
    if (user != null) {
      await _vm?.load(Uri.decodeComponent(widget.assetIdOrCode), user);
    }
  }

  Future<void> _saveStatus() async {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    if (user == null) return;
    final res = await _vm!.saveStatus(user);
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
    } else {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Update failed',
        message: res.error ?? 'Could not update asset status.',
      );
    }
  }

  Future<void> _exportPdf() async {
    final user = AppScope.of(context).authViewModel.user;
    final err = await _vm!.exportPdf(user);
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
    final user = AppScope.of(context).authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final loadedAsset = vm.asset;
        final canEditHeader = loadedAsset != null &&
            user != null &&
            canEditAssetStatusForUser(
              role: user.role,
              assignedRoomIds: user.roomIds,
              assetRoomId: loadedAsset.roomId,
            );

        return Scaffold(
          backgroundColor: semantic.background,
          appBar: UnifiedTopNavBar(
            title: 'Asset Details',
            subtitle: loadedAsset?.displayCode,
            showBackButton: true,
            showSettings: false,
            actions: [
              if (loadedAsset != null)
                TopNavActionButton(
                  icon: vm.isExportingPdf
                      ? Icons.hourglass_top_rounded
                      : Icons.picture_as_pdf_outlined,
                  tooltip: 'Export PDF',
                  onPressed: vm.isExportingPdf ? null : _exportPdf,
                ),
              if (canEditHeader)
                TopNavActionButton(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit Status',
                  onPressed: () => context
                      .push('/edit-asset/${loadedAsset.id}')
                      .then((_) => _reload()),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Builder(
                  builder: (context) {
                    if (vm.isLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final asset = vm.asset;
                    if (asset == null) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                size: 52,
                                color: semantic.warning.foreground,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Asset Not Found',
                                style: TextStyle(
                                  color: semantic.foreground,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                vm.error ??
                                    'Code "${Uri.decodeComponent(widget.assetIdOrCode)}" was not found in your accessible catalog.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: semantic.mutedInk,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: () => context.pop(),
                                child: const Text('Go Back'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final canEdit = user != null &&
                        canEditAssetStatusForUser(
                          role: user.role,
                          assignedRoomIds: user.roomIds,
                          assetRoomId: asset.roomId,
                        );
                    final readOnly = isReadOnlyRole(user?.role);
                    final warranty = evaluateWarranty(
                      warrantyEndDate: asset.warrantyEndDate,
                      warrantyMonths: asset.warrantyMonths,
                      warrantyProvider: asset.warrantyProvider,
                      dateDelivered: asset.dateDelivered,
                      datePurchased: asset.datePurchased,
                    );

                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (asset.assetImage != null &&
                            asset.assetImage!.trim().isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Container(
                                color: semantic.card,
                                child: Image.network(
                                  asset.assetImage!.trim(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 40,
                                      color: semantic.mutedInk,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        // Hero Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: semantic.heroCardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: semantic.heroCardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0x33FFFFFF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              asset.displayCode,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          StatusBadge.fromAssetStatus(context, asset.status),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        asset.displayName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (asset.brand != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          asset.brand!,
                          style: const TextStyle(
                            color: Color(0xE6FFFFFF),
                            fontSize: 15,
                          ),
                        ),
                      ],
                      if (asset.serialNumber != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'S/N: ${asset.serialNumber}',
                          style: const TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Quick actions
                Row(
                  children: [
                    if (canEdit) ...[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => context
                              .push('/edit-asset/${asset.id}')
                              .then((_) => _reload()),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit Status'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/scanner'),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: const Text('Scan New'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: vm.isExportingPdf ? null : _exportPdf,
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        label: const Text('PDF'),
                      ),
                    ),
                  ],
                ),

                if (asset.exceedsReplacementThreshold) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: semantic.danger.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: semantic.danger.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: semantic.danger.foreground,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Cumulative repair cost (${formatPhpCurrency(asset.cumulativeRepairCost)}) has reached ≥30% of unit price.',
                            style: TextStyle(
                              color: semantic.danger.foreground,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (canEdit) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: semantic.blueTintBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: semantic.blueTintBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'UPDATE STATUS',
                          style: TextStyle(
                            color: semantic.blueTintFg,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: assetStatusOptions.map((opt) {
                            final selected = vm.selectedStatus == opt.value;
                            return ChoiceChip(
                              label: Text(opt.label),
                              selected: selected,
                              onSelected: vm.isSaving
                                  ? null
                                  : (_) => vm.setSelectedStatus(opt.value),
                              selectedColor: semantic.primary,
                              backgroundColor: semantic.card,
                              side: BorderSide(
                                color: selected
                                    ? semantic.primary
                                    : semantic.border,
                              ),
                              labelStyle: TextStyle(
                                color: selected
                                    ? semantic.onPrimary
                                    : semantic.secondaryInk,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: vm.isSaving ? null : _saveStatus,
                          child: vm.isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Save Status'),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                _SectionCard(
                  title: 'ASSET INFORMATION',
                  children: [
                    DetailRow(label: 'Asset Code', value: asset.displayCode),
                    DetailRow(
                      label: 'Category',
                      value: asset.categoryName ?? '—',
                    ),
                    if (asset.subcategory != null)
                      DetailRow(label: 'Subcategory', value: asset.subcategory!),
                    DetailRow(label: 'Brand', value: asset.brand ?? '—'),
                    DetailRow(
                      label: 'Serial Number',
                      value: asset.serialNumber ?? '—',
                    ),
                    DetailRow(
                      label: 'Supplier',
                      value: asset.supplierName ?? '—',
                    ),
                    DetailRow(
                      label: 'Quantity',
                      value: '${asset.quantity ?? 1}',
                    ),
                    if (asset.price != null)
                      DetailRow(
                        label: 'Price',
                        value: formatPhpCurrency(asset.price),
                      ),
                    if (asset.datePurchased != null)
                      DetailRow(
                        label: 'Date Purchased',
                        value: asset.datePurchased!,
                      ),
                    DetailRow(
                      label: 'Warranty',
                      value: warranty.endDateYmd != null
                          ? '${warranty.label} (${warranty.endDateYmd})'
                          : warranty.label,
                      showDivider: asset.description != null,
                    ),
                    if (asset.description != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Description',
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        asset.description!,
                        style: TextStyle(
                          color: semantic.foreground,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 14),
                _SectionCard(
                  title: 'LOCATION',
                  children: [
                    DetailRow(
                      label: 'Building',
                      value: asset.buildingName ?? '—',
                    ),
                    DetailRow(label: 'Floor', value: asset.floorName ?? '—'),
                    DetailRow(label: 'Room', value: asset.roomName ?? '—'),
                    DetailRow(
                      label: 'Full Location',
                      value: asset.displayLocation,
                      showDivider: false,
                    ),
                  ],
                ),

                if (asset.specifications.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'SPECIFICATIONS',
                    children: [
                      for (var i = 0; i < asset.specifications.length; i++)
                        DetailRow(
                          label: asset.specifications[i].name,
                          value: asset.specifications[i].value,
                          showDivider: i < asset.specifications.length - 1,
                        ),
                    ],
                  ),
                ],

                if (asset.movementHistory.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'MOVEMENT HISTORY',
                    children: [
                      for (var i = 0; i < asset.movementHistory.length; i++)
                        DetailRow(
                          label: [
                            asset.movementHistory[i].movementType ?? 'Transfer',
                            if (asset.movementHistory[i].date != null)
                              asset.movementHistory[i].date!,
                          ].join(' • '),
                          value:
                              '${asset.movementHistory[i].fromLocation ?? '—'} -> ${asset.movementHistory[i].toLocation ?? '—'}',
                          showDivider: i < asset.movementHistory.length - 1,
                        ),
                    ],
                  ),
                ],

                if (readOnly) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: semantic.warning.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: semantic.warning.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          color: semantic.warning.foreground,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'View-Only Mode — Your account role cannot modify assets.',
                            style: TextStyle(
                              color: semantic.warning.foreground,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: semantic.secondaryInk,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}
