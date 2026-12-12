import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/roles.dart';
import '../ui/core/widgets/floating_nav_bar.dart';
import '../ui/features/asset_detail/views/asset_detail_screen.dart';
import '../ui/features/asset_detail/views/edit_asset_status_screen.dart';
import '../ui/features/auth/view_models/auth_view_model.dart';
import '../ui/features/auth/views/login_screen.dart';
import '../ui/features/catalog/views/catalog_screen.dart';
import '../ui/features/home/views/home_screen.dart';
import '../ui/features/repair/views/qr_lookup_scanner_page.dart';
import '../ui/features/repair/views/repair_request_screen.dart';
import '../ui/features/scanner/views/scanner_screen.dart';
import '../ui/features/settings/views/settings_screen.dart';

GoRouter createAppRouter(AuthViewModel authViewModel) {
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: authViewModel,
    redirect: (context, state) {
      if (authViewModel.isBootstrapping) {
        return null;
      }

      // Normalize custom URI schemes (`ppgsassetmobile://...`, `assetory://...`).
      final uri = state.uri;
      if (uri.scheme == 'ppgsassetmobile' || uri.scheme == 'assetory') {
        final host = uri.host.toLowerCase();
        final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
        if (host == 'asset' && seg.isNotEmpty) {
          return '/asset/${Uri.encodeComponent(seg)}';
        }
        if (host == 'room' && seg.isNotEmpty) {
          return '/room/${Uri.encodeComponent(seg)}';
        }
      }

      final loc = state.matchedLocation;
      final user = authViewModel.user;
      final role = user?.role;
      final isAuthed =
          authViewModel.isAuthenticated && normalizeRole(role).isNotEmpty;

      if (!isAuthed) {
        return loc == '/login' ? null : '/login';
      }

      if (loc == '/login' || loc == '/') {
        return isTeacherRole(role) ? '/repair' : '/home';
      }

      if (isTeacherRole(role)) {
        if (loc != '/repair' && loc != '/repair/scan' && loc != '/settings') {
          return '/repair';
        }
      }

      if (!canAccessInventoryRole(role) &&
          (loc == '/home' ||
              loc == '/scanner' ||
              loc.startsWith('/catalog') ||
              loc.startsWith('/asset/') ||
              loc.startsWith('/room/'))) {
        return canSubmitRepairRequestRole(role) ? '/repair' : '/login';
      }

      if (isRoomScopedRole(role) && loc.startsWith('/room/')) {
        final roomId = int.tryParse(state.pathParameters['id'] ?? '');
        if (roomId == null || !user!.roomIds.contains(roomId)) {
          return '/home';
        }
      }

      if (isStudentAssistantRole(role)) {
        if (loc.startsWith('/edit-asset') || loc.startsWith('/repair')) {
          return '/home';
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/scanner',
                builder: (context, state) => const ScannerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                builder: (context, state) => CatalogScreen(
                  initialCategory: state.uri.queryParameters['category'],
                  initialStatus: state.uri.queryParameters['status'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/repair',
                builder: (context, state) => const RepairRequestScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/asset/:id',
        builder: (context, state) => AssetDetailScreen(
          assetIdOrCode: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/edit-asset/:id',
        builder: (context, state) => EditAssetStatusScreen(
          assetId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/room/:id',
        builder: (context, state) => ScannerScreen(
          initialRoomId: int.tryParse(state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/catalog/scan',
        builder: (context, state) => const QrLookupScannerPage(),
      ),
      GoRoute(
        path: '/repair/scan',
        builder: (context, state) => const QrLookupScannerPage(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Page not found',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Return Home'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
