import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/user_profile.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/institutional_header_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/unified_top_nav.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/catalog_view_model.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    this.initialCategory,
    this.initialStatus,
  });

  final String? initialCategory;
  final String? initialStatus;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  CatalogViewModel? _vm;
  AuthViewModel? _authVm;
  String _boundUserScopeKey = '';
  final _searchController = TextEditingController();

  String _scopeKeyFor(UserProfile? user) {
    if (user == null) return '';
    return '${user.id}:${normalizeRole(user.role)}:${user.roomIds.join(',')}';
  }

  void _onAuthChanged() {
    final user = _authVm?.user;
    final nextKey = _scopeKeyFor(user);
    if (nextKey == _boundUserScopeKey) return;
    _boundUserScopeKey = nextKey;
    if (user != null && canAccessInventoryRole(user.role)) {
      _vm?.load(
        user,
        initialCategory: widget.initialCategory,
        initialStatus: widget.initialStatus,
      );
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
      _vm = CatalogViewModel(assetRepository: services.assetRepository);
      final user = services.authViewModel.user;
      _boundUserScopeKey = _scopeKeyFor(user);
      if (user != null && canAccessInventoryRole(user.role)) {
        _vm!.load(
          user,
          initialCategory: widget.initialCategory,
          initialStatus: widget.initialStatus,
        );
      }
    } else {
      _onAuthChanged();
    }
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCategory != widget.initialCategory ||
        oldWidget.initialStatus != widget.initialStatus) {
      _vm?.applyInitialFilters(
        category: widget.initialCategory,
        status: widget.initialStatus,
      );
    }
  }

  @override
  void dispose() {
    _authVm?.removeListener(_onAuthChanged);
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

  Future<void> _scanQrToSearch() async {
    final scanned = await context.push<String>('/catalog/scan');
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;
    _searchController.text = scanned.trim();
    _vm?.setSearchQuery(scanned.trim());
  }

  Future<void> _openStatusPicker(CatalogViewModel vm) async {
    final semantic = context.semanticColors;
    final picked = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: semantic.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text(
                'Filter by Status',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              title: const Text('All Statuses'),
              trailing: vm.selectedStatus == 'all'
                  ? Icon(Icons.check_rounded, color: semantic.primary)
                  : null,
              onTap: () => Navigator.of(sheetCtx).pop('all'),
            ),
            for (final opt in assetStatusOptions)
              ListTile(
                title: Text(opt.label),
                trailing: vm.selectedStatus == opt.value
                    ? Icon(Icons.check_rounded, color: semantic.primary)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(opt.value),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) {
      vm.setStatus(picked);
    }
  }

  Future<void> _openRoomPicker(CatalogViewModel vm) async {
    final semantic = context.semanticColors;
    final picked = await showModalBottomSheet<int?>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: semantic.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        minChildSize: 0.35,
        expand: false,
        builder: (_, scrollCtrl) => SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Text(
                  'Filter by Room',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  children: [
                    ListTile(
                      title: const Text('All Rooms'),
                      trailing: vm.selectedRoomId == null
                          ? Icon(Icons.check_rounded, color: semantic.primary)
                          : null,
                      onTap: () => Navigator.of(sheetCtx).pop(-1),
                    ),
                    for (final room in vm.rooms)
                      ListTile(
                        title: Text(room.name),
                        subtitle: (room.buildingName != null &&
                                room.buildingName!.trim().isNotEmpty)
                            ? Text(room.buildingName!)
                            : null,
                        trailing: vm.selectedRoomId == room.id
                            ? Icon(Icons.check_rounded, color: semantic.primary)
                            : null,
                        onTap: () => Navigator.of(sheetCtx).pop(room.id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      vm.setRoomId(picked < 0 ? null : picked);
    }
  }

  Future<void> _openSortPicker(CatalogViewModel vm) async {
    final semantic = context.semanticColors;
    final picked = await showModalBottomSheet<CatalogSort>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: semantic.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text(
                'Sort Assets',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            for (final option in CatalogSort.values)
              ListTile(
                title: Text(option.label),
                trailing: vm.sortBy == option
                    ? Icon(Icons.check_rounded, color: semantic.primary)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(option),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) {
      vm.setSortBy(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;

    return Scaffold(
      backgroundColor: semantic.background,
      appBar: UnifiedTopNavBar(
        title: 'Asset Catalog',
        actions: [
          TopNavActionButton(
            icon: Icons.qr_code_scanner_rounded,
            tooltip: 'Scan QR to search',
            onPressed: _scanQrToSearch,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListenableBuilder(
              listenable: vm,
              builder: (context, _) {
                final filtered = vm.filteredAssets;
                String? selectedRoomLabel;
                if (vm.selectedRoomId != null) {
                  for (final room in vm.rooms) {
                    if (room.id == vm.selectedRoomId) {
                      selectedRoomLabel = room.name;
                      break;
                    }
                  }
                }
                final statusLabel = vm.selectedStatus == 'all'
                    ? 'Status: All'
                    : 'Status: ${getAssetStatusLabel(vm.selectedStatus)}';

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
                                  hintText:
                                      'Search code (ac0001), name, serial, QR URL…',
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  suffixIcon: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (vm.searchQuery.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Clear search',
                                          onPressed: () {
                                            _searchController.clear();
                                            vm.setSearchQuery('');
                                          },
                                          icon:
                                              const Icon(Icons.cancel_rounded),
                                        ),
                                      IconButton(
                                        tooltip: 'Scan QR to search',
                                        onPressed: _scanQrToSearch,
                                        icon: const Icon(
                                          Icons.qr_code_scanner_rounded,
                                        ),
                                      ),
                                    ],
                                  ),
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
                                    final isSelected =
                                        vm.selectedCategory == cat;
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
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _FilterControlPill(
                                      icon: Icons.filter_alt_outlined,
                                      label: statusLabel,
                                      isActive: vm.selectedStatus != 'all',
                                      onTap: () => _openStatusPicker(vm),
                                    ),
                                    if (vm.rooms.length > 1) ...[
                                      const SizedBox(width: 8),
                                      _FilterControlPill(
                                        icon: Icons.meeting_room_outlined,
                                        label: selectedRoomLabel != null
                                            ? 'Room: $selectedRoomLabel'
                                            : 'Room: All',
                                        isActive: vm.selectedRoomId != null,
                                        onTap: () => _openRoomPicker(vm),
                                      ),
                                    ],
                                    const SizedBox(width: 8),
                                    _FilterControlPill(
                                      icon: Icons.sort_rounded,
                                      label: 'Sort: ${vm.sortBy.label}',
                                      isActive:
                                          vm.sortBy != CatalogSort.newest,
                                      onTap: () => _openSortPicker(vm),
                                    ),
                                    if (vm.hasActiveFilters) ...[
                                      const SizedBox(width: 8),
                                      _FilterControlPill(
                                        icon: Icons.refresh_rounded,
                                        label:
                                            'Reset (${vm.activeFilterCount})',
                                        isActive: true,
                                        isDanger: true,
                                        onTap: () {
                                          _searchController.clear();
                                          vm.clearFilters();
                                        },
                                      ),
                                    ],
                                  ],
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
                        padding: EdgeInsets.fromLTRB(
                          24,
                          24,
                          24,
                          MediaQuery.paddingOf(context).bottom + 104,
                        ),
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
        ),
      ),
    );
  }
}

class _FilterControlPill extends StatelessWidget {
  const _FilterControlPill({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.isDanger = false,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final bg = isDanger
        ? semantic.danger.background
        : (isActive ? semantic.blueTintBg : semantic.card);
    final border = isDanger
        ? semantic.danger.border
        : (isActive ? semantic.primary : semantic.border);
    final fg = isDanger
        ? semantic.danger.foreground
        : (isActive ? semantic.primary : semantic.secondaryInk);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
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
                        asset.displayLocation,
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
