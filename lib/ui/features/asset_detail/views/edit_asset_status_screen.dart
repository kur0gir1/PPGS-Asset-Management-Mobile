import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/asset_status.dart';
import '../../../../core/constants/roles.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/user_profile.dart';
import '../../../core/app_scope.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/unified_top_nav.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/asset_detail_view_model.dart';

class EditAssetStatusScreen extends StatefulWidget {
  const EditAssetStatusScreen({
    super.key,
    required this.assetId,
  });

  final String assetId;

  @override
  State<EditAssetStatusScreen> createState() => _EditAssetStatusScreenState();
}

class _EditAssetStatusScreenState extends State<EditAssetStatusScreen> {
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
      _vm?.load(widget.assetId, user);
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
        _vm!.load(widget.assetId, user);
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

  Future<void> _save() async {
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
      context.pop();
    } else {
      AppToast.show(
        context,
        type: AppToastType.error,
        title: 'Status update failed',
        message: res.error ?? 'Could not update asset status.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).authViewModel.user;
    final semantic = context.semanticColors;
    final vm = _vm!;

    return Scaffold(
      backgroundColor: semantic.background,
      appBar: const UnifiedTopNavBar(
        title: 'Update Asset Status',
        showBackButton: true,
        showSettings: false,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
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
                      Text(
                        'Asset details are unavailable.',
                        style: TextStyle(
                          color: semantic.danger.foreground,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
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

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: semantic.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: semantic.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      asset.displayName,
                      style: TextStyle(
                        color: semantic.foreground,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      asset.displayCode,
                      style: TextStyle(
                        color: semantic.mutedInk,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'STATUS',
                      style: TextStyle(
                        color: semantic.secondaryInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: assetStatusOptions.map((option) {
                        final selected = vm.selectedStatus == option.value;
                        return ChoiceChip(
                          label: Text(option.label),
                          selected: selected,
                          onSelected: (!canEdit || vm.isSaving)
                              ? null
                              : (_) => vm.setSelectedStatus(option.value),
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
                    const SizedBox(height: 20),
                    if (!canEdit)
                      Text(
                        'Current status: ${getAssetStatusLabel(asset.status)}',
                        style: TextStyle(
                          color: semantic.mutedInk,
                          fontSize: 14,
                        ),
                      )
                    else
                      FilledButton(
                        onPressed: vm.isSaving ? null : _save,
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
            );
          },
            ),
          ),
        ),
      ),
    );
  }
}
