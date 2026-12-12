import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/asset.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/scanner_view_model.dart';

class RoomInventorySheet extends StatefulWidget {
  const RoomInventorySheet({
    super.key,
    required this.viewModel,
    required this.onSaveStatus,
    required this.onClose,
  });

  final ScannerViewModel viewModel;
  final Future<void> Function(Asset asset, String newStatus) onSaveStatus;
  final VoidCallback onClose;

  @override
  State<RoomInventorySheet> createState() => _RoomInventorySheetState();
}

class _RoomInventorySheetState extends State<RoomInventorySheet> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).authViewModel.user;
    final semantic = context.semanticColors;
    final vm = widget.viewModel;
    final summary = vm.roomSummary!;
    final filtered = vm.filteredRoomAssets;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              // Room Summary Hero Card (#0B2299)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: semantic.heroCardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: semantic.heroCardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: semantic.heroAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'PHYSICAL PLANT & GENERAL SERVICES',
                              style: TextStyle(
                                color: Color(0xFFDBEAFE),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x29FFFFFF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0x47FFFFFF)),
                          ),
                          child: const Text(
                            'Room Asset Inventory & QR',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      summary.roomName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final boxWidth = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _RoomMetaBox(
                              width: boxWidth,
                              label: 'BUILDING',
                              value: summary.buildingName,
                              valueColor: Colors.white,
                            ),
                            _RoomMetaBox(
                              width: boxWidth,
                              label: 'FLOOR LEVEL',
                              value: summary.floorName,
                              valueColor: Colors.white,
                            ),
                            _RoomMetaBox(
                              width: boxWidth,
                              label: 'TOTAL ASSETS',
                              value:
                                  '${summary.totalAssets} ${summary.totalAssets == 1 ? 'Asset' : 'Assets'} (${summary.totalUnits} ${summary.totalUnits == 1 ? 'Unit' : 'Units'})',
                              valueColor: const Color(0xFF93C5FD),
                            ),
                            _RoomMetaBox(
                              width: boxWidth,
                              label: 'TOTAL VALUATION',
                              value: formatPhpCurrency(summary.totalValuation),
                              valueColor: const Color(0xFF6EE7B7),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Room search input
              TextField(
                controller: _searchController,
                onChanged: vm.setRoomSearchQuery,
                decoration: InputDecoration(
                  hintText:
                      'Search room assets by code, name, brand, serial, status...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: vm.roomSearchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            vm.setRoomSearchQuery('');
                          },
                          icon: const Icon(Icons.cancel_rounded),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final option in [
                      (value: 'all', label: 'All'),
                      for (final opt in assetStatusOptions)
                        (value: opt.value, label: opt.label),
                    ]) ...[
                      ChoiceChip(
                        label: Text(option.label),
                        selected: vm.roomStatusFilter == option.value,
                        onSelected: (_) => vm.setRoomStatusFilter(option.value),
                        selectedColor: semantic.primary,
                        backgroundColor: semantic.card,
                        side: BorderSide(
                          color: vm.roomStatusFilter == option.value
                              ? semantic.primary
                              : semantic.divider,
                        ),
                        labelStyle: TextStyle(
                          color: vm.roomStatusFilter == option.value
                              ? semantic.onPrimary
                              : semantic.secondaryInk,
                          fontSize: 12.5,
                          fontWeight: vm.roomStatusFilter == option.value
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (filtered.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: semantic.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: semantic.divider),
                  ),
                  child: Column(
                    children: [
                      Text(
                        summary.assets.isEmpty
                            ? 'No assets currently recorded in this room.'
                            : 'No assets match your search filter.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: semantic.foreground,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        summary.assets.isEmpty
                            ? 'Assets assigned to this room in the web dashboard will appear here.'
                            : 'Try clearing your search query to see all assets in this room.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map((item) {
                  final canEdit = user != null &&
                      canEditAssetStatusForUser(
                        role: user.role,
                        assignedRoomIds: user.roomIds,
                        assetRoomId: item.roomId,
                      );
                  final draft = vm.draftStatusForAsset(item);
                  final metaParts = [
                    if (item.brand != null) 'Brand: ${item.brand}',
                    if (item.serialNumber != null) 'S/N: ${item.serialNumber}',
                  ].join(' • ');

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: semantic.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: semantic.divider),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: semantic.blueTintBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: semantic.blueTintBorder,
                                  ),
                                ),
                                child: Text(
                                  item.displayCode,
                                  style: TextStyle(
                                    color: semantic.blueTintFg,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              StatusBadge.fromAssetStatus(context, item.status),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.displayName,
                            style: TextStyle(
                              color: semantic.foreground,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            metaParts.isNotEmpty
                                ? metaParts
                                : 'No brand / serial number',
                            style: TextStyle(
                              color: semantic.mutedInk,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: semantic.elevatedSurface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: semantic.divider),
                                ),
                                child: Text(
                                  item.categoryName ?? 'General',
                                  style: TextStyle(
                                    color: semantic.secondaryInk,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                formatPhpCurrency(item.price),
                                style: TextStyle(
                                  color: semantic.success.foreground,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (canEdit) ...[
                            const SizedBox(height: 14),
                            Divider(color: semantic.divider),
                            const SizedBox(height: 12),
                            Text(
                              'UPDATE STATUS',
                              style: TextStyle(
                                color: semantic.secondaryInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: assetStatusOptions.map((option) {
                                final selected = draft == option.value;
                                return ChoiceChip(
                                  label: Text(option.label),
                                  selected: selected,
                                  onSelected: vm.isSaving
                                      ? null
                                      : (_) => vm.setRoomAssetDraft(
                                            item.id,
                                            option.value,
                                          ),
                                  selectedColor: semantic.blueTintBg,
                                  backgroundColor: semantic.elevatedSurface,
                                  side: BorderSide(
                                    color: selected
                                        ? semantic.primary
                                        : semantic.border,
                                  ),
                                  labelStyle: TextStyle(
                                    color: selected
                                        ? semantic.blueTintFg
                                        : semantic.secondaryInk,
                                    fontSize: 13,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: vm.isSaving
                                  ? null
                                  : () => widget.onSaveStatus(item, draft),
                              child: vm.isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Save Status'),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text(
                                'Quantity: ${item.quantity ?? 1}',
                                style: TextStyle(
                                  color: semantic.mutedInk,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => vm.selectAssetFromRoom(item),
                                  child: const Text('View Full Details'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: semantic.card,
            border: Border(top: BorderSide(color: semantic.divider)),
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: widget.onClose,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan Another QR'),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoomMetaBox extends StatelessWidget {
  const _RoomMetaBox({
    required this.width,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final double width;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFBFDBFE),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
