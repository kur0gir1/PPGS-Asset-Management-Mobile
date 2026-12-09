import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../app_scope.dart';

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final semantic = context.semanticColors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return Tooltip(
      message: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => services.themeController.toggle(
          MediaQuery.platformBrightnessOf(context),
        ),
        child: Container(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: semantic.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: semantic.border),
          ),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            size: 18,
            color: semantic.foreground,
          ),
        ),
      ),
    );
  }
}
