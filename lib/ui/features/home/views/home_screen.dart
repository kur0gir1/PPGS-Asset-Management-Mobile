import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/user_profile.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/institutional_header_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/unified_top_nav.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/home_view_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeViewModel? _vm;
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
    if (user != null && canAccessInventoryRole(user.role)) {
      _vm?.load(user);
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
      _vm = HomeViewModel(
        assetRepository: services.assetRepository,
        repairRepository: services.repairRepository,
      );
      final user = services.authViewModel.user;
      _boundUserScopeKey = _scopeKeyFor(user);
      if (user != null && canAccessInventoryRole(user.role)) {
        _vm!.load(user);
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

  Future<void> _refresh() async {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    if (user != null) {
      await services.syncService.syncNow(user);
      await _vm?.load(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;

    return Scaffold(
      backgroundColor: semantic.background,
      appBar: const UnifiedTopNavBar(title: 'Dashboard'),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListenableBuilder(
              listenable: vm,
              builder: (context, _) {
                final inventoryStatusCards = [
                  (
                    label: 'In Use',
                    statusKey: 'in_use',
                    count: vm.inUseCount,
                    bg: semantic.success.background,
                    border: semantic.success.border,
                    fg: semantic.success.foreground,
                    icon: Icons.check_circle_outline_rounded,
                  ),
                  (
                    label: 'In Stock',
                    statusKey: 'in_stock',
                    count: vm.inStockCount,
                    bg: semantic.success.background,
                    border: semantic.success.border,
                    fg: semantic.success.foreground,
                    icon: Icons.inventory_outlined,
                  ),
                  (
                    label: 'Ordered',
                    statusKey: 'ordered',
                    count: vm.orderedCount,
                    bg: semantic.info.background,
                    border: semantic.info.border,
                    fg: semantic.info.foreground,
                    icon: Icons.receipt_long_outlined,
                  ),
                  (
                    label: 'On Delivery',
                    statusKey: 'on_delivery',
                    count: vm.onDeliveryCount,
                    bg: semantic.info.background,
                    border: semantic.info.border,
                    fg: semantic.info.foreground,
                    icon: Icons.local_shipping_outlined,
                  ),
                ];

                final attentionCards = [
                  (
                    label: 'Under Maintenance',
                    statusKey: 'under_maintenance',
                    count: vm.maintenanceCount,
                    bg: semantic.warning.background,
                    border: semantic.warning.border,
                    fg: semantic.warning.foreground,
                    icon: Icons.build_outlined,
                  ),
                  (
                    label: 'Retired',
                    statusKey: 'retired',
                    count: vm.retiredCount,
                    bg: semantic.danger.background,
                    border: semantic.danger.border,
                    fg: semantic.danger.foreground,
                    icon: Icons.archive_outlined,
                  ),
                ];

                final reportsBadge =
                    vm.pendingReportsCount > 0 ? semantic.warning : semantic.info;

                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      14,
                      18,
                      MediaQuery.paddingOf(context).bottom + 104,
                    ),
                    children: [
                      const InstitutionalHeaderCard(
                        title: 'Dashboard Overview',
                        subtitle:
                            'Real-time institutional asset tracking and status summary',
                      ),
                      const SizedBox(height: 16),

                      // Hero Scan Button
                      Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => context.go('/scanner'),
                          child: Ink(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  semantic.heroCardBg,
                                  semantic.primary,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border:
                                  Border.all(color: semantic.heroCardBorder),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x330B2299),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 62,
                                  height: 62,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Image.asset(
                                    'assets/images/lccb-logo.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Scan Asset QR Code',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Tap to scan physical asset or room inventory QR tags',
                                        style: TextStyle(
                                          color: Color(0xE6FFFFFF),
                                          fontSize: 14,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                  if (canSubmitRepairRequestRole(user?.role)) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/repair'),
                      icon: const Icon(Icons.build_circle_outlined),
                      label: const Text('Submit a Repair Request'),
                    ),
                  ],

                  const SizedBox(height: 18),
                  Text(
                    'SYSTEM OVERVIEW',
                    style: TextStyle(
                      color: semantic.secondaryInk,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Tier 1: Primary KPIs (Total Assets & Repair Reports)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _PrimaryKpiCard(
                            label: 'Total Assets',
                            count: vm.totalAssets,
                            subtitle:
                                '${vm.inUseCount} in use · ${vm.inStockCount} in stock',
                            icon: Icons.inventory_2_rounded,
                            bgColor: semantic.blueTintBg,
                            borderColor: semantic.blueTintBorder,
                            accentColor: semantic.primary,
                            fgColor: semantic.blueTintFg,
                            onTap: () => context.go('/catalog'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _PrimaryKpiCard(
                            label: 'Repair Reports',
                            count: vm.totalReportsCount,
                            subtitle:
                                '${vm.pendingReportsCount} pending · ${vm.activeReportsCount} active',
                            icon: Icons.assignment_late_outlined,
                            bgColor: reportsBadge.background,
                            borderColor: reportsBadge.border,
                            accentColor: reportsBadge.border,
                            fgColor: reportsBadge.foreground,
                            onTap: () => canSubmitRepairRequestRole(user?.role)
                                ? context.go('/repair')
                                : context.go('/catalog?status=under_maintenance'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Tier 2: Inventory Status (2x2 mobile / 4-across wide)
                  const _SubgroupLabel(title: 'INVENTORY STATUS'),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      Widget buildCard(({
                        String label,
                        String statusKey,
                        int count,
                        Color bg,
                        Color border,
                        Color fg,
                        IconData icon,
                      }) c) {
                        return _CompactStatusCard(
                          label: c.label,
                          count: c.count,
                          icon: c.icon,
                          bgColor: c.bg,
                          borderColor: c.border,
                          fgColor: c.fg,
                          onTap: () => context.go(
                            '/catalog?status=${Uri.encodeComponent(c.statusKey)}',
                          ),
                        );
                      }

                      if (constraints.maxWidth >= 560) {
                        return Row(
                          children: [
                            for (var i = 0; i < inventoryStatusCards.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: buildCard(inventoryStatusCards[i])),
                            ],
                          ],
                        );
                      }

                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: buildCard(inventoryStatusCards[0])),
                              const SizedBox(width: 8),
                              Expanded(child: buildCard(inventoryStatusCards[1])),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: buildCard(inventoryStatusCards[2])),
                              const SizedBox(width: 8),
                              Expanded(child: buildCard(inventoryStatusCards[3])),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // Tier 3: Attention & Lifecycle (balanced 2-column row)
                  const _SubgroupLabel(title: 'ATTENTION & LIFECYCLE'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < attentionCards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _CompactStatusCard(
                            label: attentionCards[i].label,
                            count: attentionCards[i].count,
                            icon: attentionCards[i].icon,
                            bgColor: attentionCards[i].bg,
                            borderColor: attentionCards[i].border,
                            fgColor: attentionCards[i].fg,
                            onTap: () => context.go(
                              '/catalog?status=${Uri.encodeComponent(attentionCards[i].statusKey)}',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'RECENT ASSETS',
                        style: TextStyle(
                          color: semantic.secondaryInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/catalog'),
                        child: Text(
                          'View All',
                          style: TextStyle(
                            color: semantic.blueTintFg,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  if (vm.isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (vm.error != null)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: semantic.danger.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: semantic.danger.border),
                      ),
                      child: Column(
                        children: [
                          Text(
                            vm.error!,
                            style: TextStyle(
                              color: semantic.danger.foreground,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: _refresh,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (vm.assets.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: semantic.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: semantic.divider),
                      ),
                      child: Text(
                        'No assets available for your account.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    ...vm.assets.take(5).map((item) {
                      final canEdit = user != null &&
                          canEditAssetStatusForUser(
                            role: user.role,
                            assignedRoomIds: user.roomIds,
                            assetRoomId: item.roomId,
                          );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _RecentAssetCard(
                          asset: item,
                          canEdit: canEdit,
                          onOpenDetails: () => context
                              .push('/asset/${Uri.encodeComponent(item.displayCode)}')
                              .then((_) => _refresh()),
                          onEditStatus: () => context
                              .push('/edit-asset/${item.id}')
                              .then((_) => _refresh()),
                        ),
                      );
                    }),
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

class _RecentAssetCard extends StatelessWidget {
  const _RecentAssetCard({
    required this.asset,
    required this.canEdit,
    required this.onOpenDetails,
    required this.onEditStatus,
  });

  final Asset asset;
  final bool canEdit;
  final VoidCallback onOpenDetails;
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
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onOpenDetails,
            child: Row(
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: semantic.foreground,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${asset.displayLocation} • Qty: ${asset.quantity ?? 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: semantic.divider),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: StatusBadge.fromAssetStatus(context, asset.status)),
              if (canEdit) ...[
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onEditStatus,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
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
                          fontSize: 14,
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
    );
  }
}

class _SubgroupLabel extends StatelessWidget {
  const _SubgroupLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            color: semantic.mutedInk,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Divider(color: semantic.divider, height: 1)),
      ],
    );
  }
}

class _PrimaryKpiCard extends StatelessWidget {
  const _PrimaryKpiCard({
    required this.label,
    required this.count,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.accentColor,
    required this.fgColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color accentColor;
  final Color fgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border(
              top: BorderSide(color: accentColor, width: 3.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: semantic.card,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(icon, size: 17, color: fgColor),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: fgColor.withValues(alpha: 0.7),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '$count',
                style: TextStyle(
                  color: fgColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: semantic.foreground,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: semantic.mutedInk,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactStatusCard extends StatelessWidget {
  const _CompactStatusCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.fgColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color fgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: semantic.divider),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border(
              left: BorderSide(color: borderColor, width: 3.5),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$count',
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(icon, size: 17, color: fgColor.withValues(alpha: 0.72)),
            ],
          ),
        ),
      ),
    );
  }
}
