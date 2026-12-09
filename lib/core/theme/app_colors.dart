import 'package:material_ui/material_ui.dart';

@immutable
class StatusBadgeColors {
  const StatusBadgeColors({
    required this.foreground,
    required this.background,
    required this.border,
  });

  final Color foreground;
  final Color background;
  final Color border;

  StatusBadgeColors lerp(StatusBadgeColors other, double t) {
    return StatusBadgeColors(
      foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      background: Color.lerp(background, other.background, t) ?? background,
      border: Color.lerp(border, other.border, t) ?? border,
    );
  }
}

/// Semantic colour tokens matching `PPGS-Asset-Management/frontend/src/index.css`.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.background,
    required this.card,
    required this.elevatedSurface,
    required this.foreground,
    required this.secondaryInk,
    required this.mutedInk,
    required this.captionInk,
    required this.primary,
    required this.primaryHover,
    required this.primaryActive,
    required this.onPrimary,
    required this.border,
    required this.inputBorder,
    required this.divider,
    required this.ring,
    required this.blueTintBg,
    required this.blueTintBorder,
    required this.blueTintFg,
    required this.navBarBg,
    required this.navBarBorder,
    required this.navBarFg,
    required this.navBarActiveBg,
    required this.navBarActiveBorder,
    required this.navBarActiveFg,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.toastSuccess,
    required this.toastAssetUpdate,
    required this.toastDanger,
    required this.heroCardBg,
    required this.heroCardBorder,
    required this.heroAccent,
  });

  final Color background;
  final Color card;
  final Color elevatedSurface;
  final Color foreground;
  final Color secondaryInk;
  final Color mutedInk;
  final Color captionInk;
  final Color primary;
  final Color primaryHover;
  final Color primaryActive;
  final Color onPrimary;
  final Color border;
  final Color inputBorder;
  final Color divider;
  final Color ring;
  final Color blueTintBg;
  final Color blueTintBorder;
  final Color blueTintFg;
  final Color navBarBg;
  final Color navBarBorder;
  final Color navBarFg;
  final Color navBarActiveBg;
  final Color navBarActiveBorder;
  final Color navBarActiveFg;
  final StatusBadgeColors success;
  final StatusBadgeColors warning;
  final StatusBadgeColors danger;
  final StatusBadgeColors info;
  final Color toastSuccess;
  final Color toastAssetUpdate;
  final Color toastDanger;
  final Color heroCardBg;
  final Color heroCardBorder;
  final Color heroAccent;

  /// Exact Light theme tokens from `PPGS-Asset-Management/frontend/src/index.css` `:root`.
  static const AppSemanticColors light = AppSemanticColors(
    background: Color(0xFFF8FAFC),
    card: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFF1F5F9),
    foreground: Color(0xFF070503),
    secondaryInk: Color(0xFF0F172A),
    mutedInk: Color(0xFF263346),
    captionInk: Color(0xFF334155),
    primary: Color(0xFF0B2299),
    primaryHover: Color(0xFF07176B),
    primaryActive: Color(0xFF05104A),
    onPrimary: Color(0xFFFFFFFF),
    border: Color(0xFFCBD5E1),
    inputBorder: Color(0xFF94A3B8),
    divider: Color(0xFFE2E8F0),
    ring: Color(0xFF0B2299),
    blueTintBg: Color(0xFFEFF6FF),
    blueTintBorder: Color(0xFFBFDBFE),
    blueTintFg: Color(0xFF0B2299),
    navBarBg: Color(0xFFFFFFFF),
    navBarBorder: Color(0xFFE2E8F0),
    navBarFg: Color(0xFF263346),
    navBarActiveBg: Color(0xFF0B2299),
    navBarActiveBorder: Color(0xFF07176B),
    navBarActiveFg: Color(0xFFFFFFFF),
    success: StatusBadgeColors(
      foreground: Color(0xFF023E2B),
      background: Color(0xFFD1FAE5),
      border: Color(0xFFA7F3D0),
    ),
    warning: StatusBadgeColors(
      foreground: Color(0xFF5C2B09),
      background: Color(0xFFFEF9C3),
      border: Color(0xFFFDE047),
    ),
    danger: StatusBadgeColors(
      foreground: Color(0xFF781528),
      background: Color(0xFFFFE4E6),
      border: Color(0xFFFECDD3),
    ),
    info: StatusBadgeColors(
      foreground: Color(0xFF0C3D6A),
      background: Color(0xFFE0F2FE),
      border: Color(0xFFBAE6FD),
    ),
    toastSuccess: Color(0xFF16A34A),
    toastAssetUpdate: Color(0xFF0B2299),
    toastDanger: Color(0xFFDC2626),
    heroCardBg: Color(0xFF0B2299),
    heroCardBorder: Color(0xFF07176B),
    heroAccent: Color(0xFF93C5FD),
  );

  /// Exact Dark theme tokens from `PPGS-Asset-Management/frontend/src/index.css` `.dark`.
  static const AppSemanticColors dark = AppSemanticColors(
    background: Color(0xFF020617),
    card: Color(0xFF0F172A),
    elevatedSurface: Color(0xFF1E293B),
    foreground: Color(0xFFF8FAFC),
    secondaryInk: Color(0xFFCBD5E1),
    mutedInk: Color(0xFF94A3B8),
    captionInk: Color(0xFF94A3B8),
    primary: Color(0xFF2563EB),
    primaryHover: Color(0xFF1D4ED8),
    primaryActive: Color(0xFF1E40AF),
    onPrimary: Color(0xFFFFFFFF),
    border: Color(0xFF1E293B),
    inputBorder: Color(0xFF1E293B),
    divider: Color(0xFF1E293B),
    ring: Color(0xFF3B82F6),
    blueTintBg: Color(0x401E3A8A),
    blueTintBorder: Color(0x4D3B82F6),
    blueTintFg: Color(0xFF93C5FD),
    navBarBg: Color(0xFF0B0F19),
    navBarBorder: Color(0xFF1E293B),
    navBarFg: Color(0xFF94A3B8),
    navBarActiveBg: Color(0x332563EB),
    navBarActiveBorder: Color(0x4D3B82F6),
    navBarActiveFg: Color(0xFF60A5FA),
    success: StatusBadgeColors(
      foreground: Color(0xFF86EFAC),
      background: Color(0x66064E3B),
      border: Color(0xFF047857),
    ),
    warning: StatusBadgeColors(
      foreground: Color(0xFFFDE047),
      background: Color(0x66451A03),
      border: Color(0xFF78350F),
    ),
    danger: StatusBadgeColors(
      foreground: Color(0xFFFECDD3),
      background: Color(0x664C0519),
      border: Color(0xFF9F1239),
    ),
    info: StatusBadgeColors(
      foreground: Color(0xFFBAE6FD),
      background: Color(0x66082F49),
      border: Color(0xFF0369A1),
    ),
    toastSuccess: Color(0xFF16A34A),
    toastAssetUpdate: Color(0xFF2563EB),
    toastDanger: Color(0xFFDC2626),
    heroCardBg: Color(0xFF0B2299),
    heroCardBorder: Color(0xFF1E40AF),
    heroAccent: Color(0xFF93C5FD),
  );

  @override
  AppSemanticColors copyWith({
    Color? background,
    Color? card,
    Color? elevatedSurface,
    Color? foreground,
    Color? secondaryInk,
    Color? mutedInk,
    Color? captionInk,
    Color? primary,
    Color? primaryHover,
    Color? primaryActive,
    Color? onPrimary,
    Color? border,
    Color? inputBorder,
    Color? divider,
    Color? ring,
    Color? blueTintBg,
    Color? blueTintBorder,
    Color? blueTintFg,
    Color? navBarBg,
    Color? navBarBorder,
    Color? navBarFg,
    Color? navBarActiveBg,
    Color? navBarActiveBorder,
    Color? navBarActiveFg,
    StatusBadgeColors? success,
    StatusBadgeColors? warning,
    StatusBadgeColors? danger,
    StatusBadgeColors? info,
    Color? toastSuccess,
    Color? toastAssetUpdate,
    Color? toastDanger,
    Color? heroCardBg,
    Color? heroCardBorder,
    Color? heroAccent,
  }) {
    return AppSemanticColors(
      background: background ?? this.background,
      card: card ?? this.card,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      foreground: foreground ?? this.foreground,
      secondaryInk: secondaryInk ?? this.secondaryInk,
      mutedInk: mutedInk ?? this.mutedInk,
      captionInk: captionInk ?? this.captionInk,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryActive: primaryActive ?? this.primaryActive,
      onPrimary: onPrimary ?? this.onPrimary,
      border: border ?? this.border,
      inputBorder: inputBorder ?? this.inputBorder,
      divider: divider ?? this.divider,
      ring: ring ?? this.ring,
      blueTintBg: blueTintBg ?? this.blueTintBg,
      blueTintBorder: blueTintBorder ?? this.blueTintBorder,
      blueTintFg: blueTintFg ?? this.blueTintFg,
      navBarBg: navBarBg ?? this.navBarBg,
      navBarBorder: navBarBorder ?? this.navBarBorder,
      navBarFg: navBarFg ?? this.navBarFg,
      navBarActiveBg: navBarActiveBg ?? this.navBarActiveBg,
      navBarActiveBorder: navBarActiveBorder ?? this.navBarActiveBorder,
      navBarActiveFg: navBarActiveFg ?? this.navBarActiveFg,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      toastSuccess: toastSuccess ?? this.toastSuccess,
      toastAssetUpdate: toastAssetUpdate ?? this.toastAssetUpdate,
      toastDanger: toastDanger ?? this.toastDanger,
      heroCardBg: heroCardBg ?? this.heroCardBg,
      heroCardBorder: heroCardBorder ?? this.heroCardBorder,
      heroAccent: heroAccent ?? this.heroAccent,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      background: Color.lerp(background, other.background, t) ?? background,
      card: Color.lerp(card, other.card, t) ?? card,
      elevatedSurface:
          Color.lerp(elevatedSurface, other.elevatedSurface, t) ??
          elevatedSurface,
      foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      secondaryInk:
          Color.lerp(secondaryInk, other.secondaryInk, t) ?? secondaryInk,
      mutedInk: Color.lerp(mutedInk, other.mutedInk, t) ?? mutedInk,
      captionInk: Color.lerp(captionInk, other.captionInk, t) ?? captionInk,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryHover:
          Color.lerp(primaryHover, other.primaryHover, t) ?? primaryHover,
      primaryActive:
          Color.lerp(primaryActive, other.primaryActive, t) ?? primaryActive,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      border: Color.lerp(border, other.border, t) ?? border,
      inputBorder:
          Color.lerp(inputBorder, other.inputBorder, t) ?? inputBorder,
      divider: Color.lerp(divider, other.divider, t) ?? divider,
      ring: Color.lerp(ring, other.ring, t) ?? ring,
      blueTintBg: Color.lerp(blueTintBg, other.blueTintBg, t) ?? blueTintBg,
      blueTintBorder:
          Color.lerp(blueTintBorder, other.blueTintBorder, t) ?? blueTintBorder,
      blueTintFg: Color.lerp(blueTintFg, other.blueTintFg, t) ?? blueTintFg,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t) ?? navBarBg,
      navBarBorder:
          Color.lerp(navBarBorder, other.navBarBorder, t) ?? navBarBorder,
      navBarFg: Color.lerp(navBarFg, other.navBarFg, t) ?? navBarFg,
      navBarActiveBg:
          Color.lerp(navBarActiveBg, other.navBarActiveBg, t) ?? navBarActiveBg,
      navBarActiveBorder:
          Color.lerp(navBarActiveBorder, other.navBarActiveBorder, t) ??
          navBarActiveBorder,
      navBarActiveFg:
          Color.lerp(navBarActiveFg, other.navBarActiveFg, t) ?? navBarActiveFg,
      success: success.lerp(other.success, t),
      warning: warning.lerp(other.warning, t),
      danger: danger.lerp(other.danger, t),
      info: info.lerp(other.info, t),
      toastSuccess:
          Color.lerp(toastSuccess, other.toastSuccess, t) ?? toastSuccess,
      toastAssetUpdate:
          Color.lerp(toastAssetUpdate, other.toastAssetUpdate, t) ??
          toastAssetUpdate,
      toastDanger: Color.lerp(toastDanger, other.toastDanger, t) ?? toastDanger,
      heroCardBg: Color.lerp(heroCardBg, other.heroCardBg, t) ?? heroCardBg,
      heroCardBorder:
          Color.lerp(heroCardBorder, other.heroCardBorder, t) ?? heroCardBorder,
      heroAccent: Color.lerp(heroAccent, other.heroAccent, t) ?? heroAccent,
    );
  }
}

extension AppSemanticColorsBuildContext on BuildContext {
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
