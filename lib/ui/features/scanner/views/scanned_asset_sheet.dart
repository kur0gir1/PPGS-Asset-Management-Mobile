import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/warranty_utils.dart';
import '../../../../data/models/asset.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/detail_row.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/scanner_view_model.dart';

class ScannedAssetSheet extends StatelessWidget {
  const ScannedAssetSheet({
    super.key,
    required this.viewModel,
    required this.onSaveStatus,
    required this.onExportPdf,
    required this.onRescan,
  });

  final ScannerViewModel viewModel;
  final Future<void> Function(Asset asset, String newStatus) onSaveStatus;
  final VoidCallback onExportPdf;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).authViewModel.user;
    final semantic = context.semanticColors;
    final asset = viewModel.foundAsset!;
    final canEdit = user != null &&
        canEditAssetStatusForUser(
          role: user.role,
          assignedRoomIds: user.roomIds,
          assetRoomId: asset.roomId,
        );
    final warranty = evaluateWarranty(
      warrantyEndDate: asset.warrantyEndDate,
      warrantyMonths: asset.warrantyMonths,
      warrantyProvider: asset.warrantyProvider,
      dateDelivered: asset.dateDelivered,
      datePurchased: asset.datePurchased,
    );

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
        // Asset Title Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: semantic.heroCardBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x2EFFFFFF),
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
              const SizedBox(height: 10),
              Text(
                asset.displayName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (asset.brand != null || asset.serialNumber != null) ...[
                const SizedBox(height: 4),
                Text(
                  [
                    if (asset.brand != null) asset.brand!,
                    if (asset.serialNumber != null) 'S/N: ${asset.serialNumber}',
                  ].join(' • '),
                  style: const TextStyle(
                    color: Color(0xE0FFFFFF),
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (canEdit) ...[
          Container(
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
                  'UPDATE STATUS',
                  style: TextStyle(
                    color: semantic.secondaryInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: assetStatusOptions.map((option) {
                    final selected =
                        viewModel.singleAssetStatusDraft == option.value;
                    return ChoiceChip(
                      label: Text(option.label),
                      selected: selected,
                      onSelected: viewModel.isSaving
                          ? null
                          : (_) => viewModel.setSingleAssetDraft(option.value),
                      selectedColor: semantic.blueTintBg,
                      backgroundColor: semantic.elevatedSurface,
                      side: BorderSide(
                        color: selected ? semantic.primary : semantic.border,
                      ),
                      labelStyle: TextStyle(
                        color: selected
                            ? semantic.blueTintFg
                            : semantic.secondaryInk,
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: viewModel.isSaving
                      ? null
                      : () => onSaveStatus(
                            asset,
                            viewModel.singleAssetStatusDraft,
                          ),
                  child: viewModel.isSaving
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
          const SizedBox(height: 12),
        ],

        // Details Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: semantic.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: semantic.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ASSET INFORMATION',
                style: TextStyle(
                  color: semantic.blueTintFg,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              DetailRow(label: 'Asset Code', value: asset.displayCode),
              DetailRow(label: 'Category', value: asset.categoryName ?? '—'),
              DetailRow(label: 'Brand', value: asset.brand ?? '—'),
              DetailRow(
                label: 'Serial Number',
                value: asset.serialNumber ?? '—',
              ),
              DetailRow(
                label: 'Status',
                value: getAssetStatusLabel(asset.status),
              ),
              DetailRow(label: 'Supplier', value: asset.supplierName ?? '—'),
              const SizedBox(height: 16),
              Text(
                'LOCATION',
                style: TextStyle(
                  color: semantic.blueTintFg,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              DetailRow(label: 'Building', value: asset.buildingName ?? '—'),
              DetailRow(label: 'Floor', value: asset.floorName ?? '—'),
              DetailRow(label: 'Room', value: asset.roomName ?? '—'),
              if (asset.price != null || asset.datePurchased != null) ...[
                const SizedBox(height: 16),
                Text(
                  'PURCHASE & WARRANTY',
                  style: TextStyle(
                    color: semantic.blueTintFg,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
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
                  showDivider: false,
                ),
              ],
              if (asset.description != null) ...[
                const SizedBox(height: 16),
                Text(
                  'DESCRIPTION',
                  style: TextStyle(
                    color: semantic.blueTintFg,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  asset.description!,
                  style: TextStyle(
                    color: semantic.secondaryInk,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
              if (asset.specifications.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'SPECIFICATIONS',
                  style: TextStyle(
                    color: semantic.blueTintFg,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < asset.specifications.length; i++)
                  DetailRow(
                    label: asset.specifications[i].name,
                    value: asset.specifications[i].value,
                    showDivider: i < asset.specifications.length - 1,
                  ),
              ],
            ],
          ),
        ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: semantic.card,
            border: Border(top: BorderSide(color: semantic.divider)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: viewModel.isExportingPdf ? null : onExportPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onRescan,
                    child: const Text('Scan Another QR'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
