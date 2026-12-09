import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(
        brightness: Brightness.light,
        semantic: AppSemanticColors.light,
        destructive: const Color(0xFF781528),
        secondaryContainer: const Color(0xFFE2E8F0),
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        semantic: AppSemanticColors.dark,
        destructive: const Color(0xFFF43F5E),
        secondaryContainer: const Color(0xFF1E293B),
      );

  static ThemeData _build({
    required Brightness brightness,
    required AppSemanticColors semantic,
    required Color destructive,
    required Color secondaryContainer,
  }) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: semantic.primary,
      onPrimary: semantic.onPrimary,
      primaryContainer: semantic.blueTintBg,
      onPrimaryContainer: semantic.blueTintFg,
      secondary: secondaryContainer,
      onSecondary: semantic.foreground,
      secondaryContainer: semantic.elevatedSurface,
      onSecondaryContainer: semantic.secondaryInk,
      tertiary: semantic.info.foreground,
      onTertiary: semantic.onPrimary,
      error: destructive,
      onError: const Color(0xFFFFFFFF),
      errorContainer: semantic.danger.background,
      onErrorContainer: semantic.danger.foreground,
      surface: semantic.background,
      onSurface: semantic.foreground,
      surfaceContainerLowest: semantic.card,
      surfaceContainerLow: semantic.elevatedSurface,
      surfaceContainer: semantic.card,
      surfaceContainerHigh: semantic.elevatedSurface,
      onSurfaceVariant: semantic.mutedInk,
      outline: semantic.inputBorder,
      outlineVariant: semantic.divider,
    );

    final baseTextTheme = TextTheme(
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        color: semantic.foreground,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: semantic.foreground,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: semantic.foreground,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: semantic.foreground,
        height: 1.4,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: semantic.secondaryInk,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: semantic.onPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: semantic.mutedInk,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: semantic.background,
      textTheme: baseTextTheme,
      extensions: [semantic],
      appBarTheme: AppBarTheme(
        backgroundColor: semantic.card,
        foregroundColor: semantic.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: semantic.foreground,
        ),
        shape: Border(
          bottom: BorderSide(color: semantic.divider, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: semantic.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: semantic.divider, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: semantic.divider,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: semantic.card,
        hintStyle: TextStyle(
          color: brightness == Brightness.dark
              ? const Color(0xFF64748B)
              : semantic.captionInk,
          fontSize: 15,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: semantic.inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: semantic.inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: semantic.ring, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: destructive, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: destructive, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: semantic.primary,
          foregroundColor: semantic.onPrimary,
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: semantic.foreground,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: semantic.border, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
