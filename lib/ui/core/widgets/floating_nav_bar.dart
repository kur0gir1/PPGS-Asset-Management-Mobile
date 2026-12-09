import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/roles.dart';
import '../../../core/theme/app_colors.dart';
import '../app_scope.dart';

class NavTabItem {
  const NavTabItem({
    required this.branchIndex,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final int branchIndex;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class AppShellScaffold extends StatelessWidget {
  const AppShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  List<NavTabItem> _tabsForRole(String? role) {
    if (isTeacherRole(role)) return const [];
    final tabs = <NavTabItem>[
      const NavTabItem(
        branchIndex: 0,
        label: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      const NavTabItem(
        branchIndex: 1,
        label: 'Scanner',
        icon: Icons.qr_code_scanner_outlined,
        activeIcon: Icons.qr_code_scanner_rounded,
      ),
      const NavTabItem(
        branchIndex: 2,
        label: 'Category',
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
      ),
    ];
    if (canSubmitRepairRequestRole(role)) {
      tabs.add(
        const NavTabItem(
          branchIndex: 3,
          label: 'Repair',
          icon: Icons.build_circle_outlined,
          activeIcon: Icons.build_circle_rounded,
        ),
      );
    }
    return tabs;
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ListenableBuilder(
      listenable: services.authViewModel,
      builder: (context, _) {
        final role = services.authViewModel.user?.role;
        final tabs = _tabsForRole(role);

        return Scaffold(
          body: Stack(
            children: [
              Positioned.fill(child: navigationShell),
              if (tabs.isNotEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: MediaQuery.paddingOf(context).bottom + 12,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: _FloatingNavBar(
                        tabs: tabs,
                        currentBranchIndex: navigationShell.currentIndex,
                        onSelect: (branchIndex) {
                          navigationShell.goBranch(
                            branchIndex,
                            initialLocation:
                                branchIndex == navigationShell.currentIndex,
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.tabs,
    required this.currentBranchIndex,
    required this.onSelect,
  });

  final List<NavTabItem> tabs;
  final int currentBranchIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: semantic.navBarBg,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: semantic.navBarBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24020617),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: tabs.map((tab) {
          final isActive = tab.branchIndex == currentBranchIndex;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isActive,
              label: tab.label,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: () => onSelect(tab.branchIndex),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  constraints: const BoxConstraints(minHeight: 50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isActive ? semantic.navBarActiveBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(28),
                    border: isActive
                        ? Border.all(color: semantic.navBarActiveBorder, width: 1)
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isActive ? tab.activeIcon : tab.icon,
                        size: 20,
                        color: isActive ? semantic.navBarActiveFg : semantic.navBarFg,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color:
                              isActive ? semantic.navBarActiveFg : semantic.navBarFg,
                          fontSize: 12,
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
