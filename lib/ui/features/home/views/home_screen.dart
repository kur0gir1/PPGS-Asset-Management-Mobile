import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/asset.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/institutional_header_card.dart';
import '../../../core/widgets/logout_confirm_dialog.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/sync_status_pill.dart';
import '../../../core/widgets/theme_toggle_button.dart';
import '../../../core/widgets/update_banner.dart';
import '../view_models/home_view_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_vm == null) {
      final services = AppScope.of(context);
      _vm = HomeViewModel(assetRepository: services.assetRepository);
      final user = services.authViewModel.user;
      if (user != null && canAccessInventoryRole(user.role)) {
        _vm!.load(user);
      }
    }
  }

  @override
  void dispose() {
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

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final user = services.authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;

    return Scaffold(
      backgroundColor: semantic.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final isOnline = vm.syncStatus?.isOnline;
            final overviewCards = [
              (
                label: 'Total Assets',
                count: vm.totalAssets,
                bg: semantic.card,
                border: semantic.primary,
                fg: semantic.blueTintFg,
                labelFg: semantic.mutedInk,
              ),
              (
                label: 'In Use',
                count: vm.inUseCount,
                bg: semantic.success.background,
                border: semantic.success.border,
                fg: semantic.success.foreground,
                labelFg: semantic.success.foreground,
              ),
              (
                label: 'In Stock',
                count: vm.inStockCount,
                bg: semantic.success.background,
                border: semantic.success.border,
                fg: semantic.success.foreground,
                labelFg: semantic.success.foreground,
              ),
              (
                label: 'Ordered',
                count: vm.orderedCount,
                bg: semantic.info.background,
                border: semantic.info.border,
                fg: semantic.info.foreground,
                labelFg: semantic.info.foreground,
              ),
              (
                label: 'On Delivery',
                count: vm.onDeliveryCount,
                bg: semantic.info.background,
                border: semantic.info.border,
                fg: semantic.info.foreground,
                labelFg: semantic.info.foreground,
              ),
              (
                label: 'Under Maintenance',
                count: vm.maintenanceCount,
                bg: semantic.warning.background,
                border: semantic.warning.border,
                fg: semantic.warning.foreground,
                labelFg: semantic.warning.foreground,
              ),
              (
                label: 'Retired',
                count: vm.retiredCount,
                bg: semantic.danger.background,
                border: semantic.danger.border,
                fg: semantic.danger.foreground,
                labelFg: semantic.danger.foreground,
              ),
            ];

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
                  // Top identity & actions bar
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
                      SyncStatusPill(
                        fallbackOnline: isOnline,
                        onSyncCompleted: () {
                          final current = AppScope.of(context).authViewModel.user;
                          if (current != null) _vm?.load(current);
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.logout_rounded,
                                size: 16,
                                color: semantic.danger.foreground,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Logout',
                                style: TextStyle(
                                  color: semantic.danger.foreground,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const InstitutionalHeaderCard(
                    title: 'Dashboard Overview',
                    subtitle:
                        'Real-time institutional asset tracking and status summary',
                  ),
                  const SizedBox(height: 12),
                  const UpdateBanner(),
                  const SizedBox(height: 4),

                  // Hero Scan Button
                  Material(
                    color: semantic.heroCardBg,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => context.go('/scanner'),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: semantic.heroCardBorder),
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
                                crossAxisAlignment: CrossAxisAlignment.start,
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

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cardWidth = (constraints.maxWidth - 16) / 3;
                      final effectiveWidth = cardWidth < 102
                          ? (constraints.maxWidth - 8) / 2
                          : cardWidth;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: overviewCards.map((card) {
                          return Container(
                            width: effectiveWidth,
                            constraints: const BoxConstraints(minHeight: 74),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: card.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: semantic.divider),
                            ),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border(
                                left: BorderSide(color: card.border, width: 3.5),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${card.count}',
                                  style: TextStyle(
                                    color: card.fg,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  card.label,
                                  style: TextStyle(
                                    color: card.labelFg,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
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
