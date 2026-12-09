import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/asset.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/institutional_header_card.dart';
import '../../../core/widgets/settings_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/catalog_view_model.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.initialCategory});

  final String? initialCategory;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  CatalogViewModel? _vm;
  final _searchController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_vm == null) {
      final services = AppScope.of(context);
      _vm = CatalogViewModel(assetRepository: services.assetRepository);
      final user = services.authViewModel.user;
      if (user != null && canAccessInventoryRole(user.role)) {
        _vm!.load(user, initialCategory: widget.initialCategory);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final user = AppScope.of(context).authViewModel.user;
    if (user != null) {
      await _vm?.load(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;

    return Scaffold(
      backgroundColor: semantic.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final filtered = vm.filteredAssets;
            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  user != null
                                      ? '${formatRoleLabel(user.role).toUpperCase()} — ${user.username}'
                                      : 'PPGS ASSET MOBILE',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: semantic.foreground,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const SettingsButton(),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const InstitutionalHeaderCard(
                            title: 'Asset Category',
                            subtitle:
                                'Browse, search, and filter institutional inventory by category',
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _searchController,
                            onChanged: vm.setSearchQuery,
                            decoration: InputDecoration(
                              hintText: 'Search by code, name, serial, location…',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: vm.searchQuery.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _searchController.clear();
                                        vm.setSearchQuery('');
                                      },
                                      icon: const Icon(Icons.cancel_rounded),
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 44,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: vm.categories.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final cat = vm.categories[index];
                                final isSelected = vm.selectedCategory == cat;
                                return ChoiceChip(
                                  label: Text(cat),
                                  selected: isSelected,
                                  onSelected: (_) => vm.setCategory(cat),
                                  selectedColor: semantic.primary,
                                  backgroundColor: semantic.card,
                                  side: BorderSide(
                                    color: isSelected
                                        ? semantic.primary
                                        : semantic.divider,
                                  ),
                                  labelStyle: TextStyle(
                                    color: isSelected
                                        ? semantic.onPrimary
                                        : semantic.secondaryInk,
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (!vm.isLoading)
                            Text(
                              '${filtered.length} asset${filtered.length == 1 ? '' : 's'} found',
                              style: TextStyle(
                                color: semantic.mutedInk,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                  if (vm.isLoading)
                    const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.folder_open_rounded,
                              size: 48,
                              color: semantic.mutedInk,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No assets found',
                              style: TextStyle(
                                color: semantic.foreground,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              vm.error ??
                                  'Check your API connection or adjust your search',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: semantic.mutedInk,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        0,
                        18,
                        MediaQuery.paddingOf(context).bottom + 104,
                      ),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final canEdit = user != null &&
                              canEditAssetStatusForUser(
                                role: user.role,
                                assignedRoomIds: user.roomIds,
                                assetRoomId: item.roomId,
                              );
                          return _CatalogAssetCard(
                            asset: item,
                            canEdit: canEdit,
                            onTap: () => context
                                .push('/asset/${Uri.encodeComponent(item.displayCode)}')
                                .then((_) => _refresh()),
                            onEditStatus: () => context
                                .push('/edit-asset/${item.id}')
                                .then((_) => _refresh()),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CatalogAssetCard extends StatelessWidget {
  const _CatalogAssetCard({
    required this.asset,
    required this.canEdit,
    required this.onTap,
    required this.onEditStatus,
  });

  final Asset asset;
  final bool canEdit;
  final VoidCallback onTap;
  final VoidCallback onEditStatus;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: semantic.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: semantic.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: semantic.blueTintBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: semantic.blueTintBorder),
                ),
                child: Text(
                  asset.displayCode,
                  style: TextStyle(
                    color: semantic.blueTintFg,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusBadge.fromAssetStatus(context, asset.status),
                  if (canEdit) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onEditStatus,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 34),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.blueTintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: semantic.blueTintBorder),
                        ),
                        child: Center(
                          child: Text(
                            'Edit Status',
                            style: TextStyle(
                              color: semantic.blueTintFg,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asset.displayName,
                  style: TextStyle(
                    color: semantic.foreground,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (asset.brand != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    asset.brand!,
                    style: TextStyle(
                      color: semantic.mutedInk,
                      fontSize: 14,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Divider(color: semantic.divider),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: semantic.mutedInk,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${asset.displayLocation} • Qty: ${asset.quantity ?? 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      asset.categoryName ?? 'General',
                      style: TextStyle(
                        color: semantic.blueTintFg,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
