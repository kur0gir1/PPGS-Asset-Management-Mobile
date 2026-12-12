import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    return Tooltip(
      message: 'Settings',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.push('/settings'),
        child: Container(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: semantic.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: semantic.border),
          ),
          child: Icon(
            Icons.settings_rounded,
            size: 18,
            color: semantic.foreground,
          ),
        ),
      ),
    );
  }
}
