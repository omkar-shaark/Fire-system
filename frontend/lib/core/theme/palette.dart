import 'package:flutter/material.dart';

import '../../shared/models/enums.dart';

/// Every color of the interface, once for dark and once for light. Widgets
/// read them with `context.palette` and never name a color themselves.
///
/// Normal conditions stay neutral. Red is kept for faults. Text colors have at
/// least 4.5:1 contrast on every surface; [offline] and the system colors are
/// for drawings and need only 3:1.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.brightness,
    required this.background,
    required this.sidebar,
    required this.surface,
    required this.surfaceSecondary,
    required this.surfaceRaised,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.accent,
    required this.accentFill,
    required this.hydrant,
    required this.sprinkler,
    required this.terrace,
    required this.diesel,
    required this.running,
    required this.stopped,
    required this.warning,
    required this.critical,
    required this.criticalText,
    required this.offline,
    required this.metalLight,
    required this.metal,
    required this.metalDark,
    required this.outline,
    required this.shadow,
  });

  static const dark = Palette(
    brightness: Brightness.dark,
    background: Color(0xFF080D14),
    sidebar: Color(0xFF0D131D),
    surface: Color(0xFF111B28),
    surfaceSecondary: Color(0xFF162231),
    surfaceRaised: Color(0xFF1D2C3E),
    border: Color(0xFF243244),
    text: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF94A3B8),
    accent: Color(0xFF60A5FA),
    accentFill: Color(0xFF2563EB),
    hydrant: Color(0xFF3B82F6),
    sprinkler: Color(0xFF14B8A6),
    terrace: Color(0xFFA78BFA),
    diesel: Color(0xFFF59E0B),
    running: Color(0xFF22C55E),
    stopped: Color(0xFF94A3B8),
    warning: Color(0xFFF59E0B),
    critical: Color(0xFFEF4444),
    criticalText: Color(0xFFF87171),
    offline: Color(0xFF64748B),
    metalLight: Color(0xFF8C9DB3),
    metal: Color(0xFF52647B),
    metalDark: Color(0xFF26354A),
    outline: Color(0xFF0A121D),
    shadow: Color(0x40000000),
  );

  static const light = Palette(
    brightness: Brightness.light,
    background: Color(0xFFEDF1F6),
    sidebar: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceSecondary: Color(0xFFF4F7FA),
    surfaceRaised: Color(0xFFE6ECF3),
    border: Color(0xFFD3DCE6),
    text: Color(0xFF0F1B2A),
    textSecondary: Color(0xFF4D5E74),
    accent: Color(0xFF1D5FD1),
    accentFill: Color(0xFF1D5FD1),
    hydrant: Color(0xFF2563EB),
    sprinkler: Color(0xFF0D9488),
    terrace: Color(0xFF7C3AED),
    diesel: Color(0xFFB86500),
    running: Color(0xFF15773A),
    stopped: Color(0xFF4D5E74),
    warning: Color(0xFF9A5B00),
    critical: Color(0xFFC81E1E),
    criticalText: Color(0xFFC81E1E),
    offline: Color(0xFF64748B),
    metalLight: Color(0xFFE3E9F0),
    metal: Color(0xFFAEBBCA),
    metalDark: Color(0xFF7D8DA1),
    outline: Color(0xFF3D4D61),
    shadow: Color(0x14233A55),
  );

  final Brightness brightness;
  final Color background;
  final Color sidebar;
  final Color surface;
  final Color surfaceSecondary;

  /// Selected and hovered items, menus and tooltips.
  final Color surfaceRaised;
  final Color border;
  final Color text;
  final Color textSecondary;

  /// Links, selection and focus.
  final Color accent;

  /// Behind the white label of the main button.
  final Color accentFill;

  final Color hydrant;
  final Color sprinkler;
  final Color terrace;
  final Color diesel;

  final Color running;
  final Color stopped;
  final Color warning;
  final Color critical;
  final Color criticalText;
  final Color offline;

  // Equipment illustrations.
  final Color metalLight;
  final Color metal;
  final Color metalDark;
  final Color outline;
  final Color shadow;

  /// Solid background of an active alarm, and what stands on it.
  static const alarm = Color(0xFFB91C1C);
  static const onAlarm = Color(0xFFFFFFFF);

  /// Solid background for lost contact, and what stands on it.
  static const caution = Color(0xFFF59E0B);
  static const onCaution = Color(0xFF111B28);

  static const radius = 14.0;
  static const radiusSmall = 8.0;

  bool get isDark => brightness == Brightness.dark;

  Color system(GroupType type) => switch (type) {
    GroupType.hydrant => hydrant,
    GroupType.sprinkler => sprinkler,
    GroupType.terraceBooster => terrace,
    GroupType.diesel => diesel,
    GroupType.other => accent,
  };

  @override
  Palette copyWith() => this;

  /// The themes change at once: half-mixed state colors would mean nothing.
  @override
  Palette lerp(Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

extension PaletteContext on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
}
