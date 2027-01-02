import 'package:flutter/material.dart';

const tabularFigures = [FontFeature.tabularFigures()];

/// The app's colors. Green, red and amber are reserved for what the panel
/// reports, and are never used as decoration.
class Tones extends ThemeExtension<Tones> {
  const Tones({
    required this.ground,
    required this.surface,
    required this.line,
    required this.ink,
    required this.muted,
    required this.running,
    required this.fault,
    required this.caution,
    required this.well,
    required this.runningWell,
    required this.faultWell,
  });

  static const light = Tones(
    ground: Color(0xFFE9EEF2),
    surface: Color(0xFFFFFFFF),
    line: Color(0xFFD3DCE4),
    ink: Color(0xFF14273A),
    muted: Color(0xFF52667A),
    running: Color(0xFF0A7D4B),
    fault: Color(0xFFBF241C),
    caution: Color(0xFF8F5600),
    well: Color(0xFFF1F5F8),
    runningWell: Color(0xFFE0F3E9),
    faultWell: Color(0xFFFBE6E4),
  );

  static const dark = Tones(
    ground: Color(0xFF0D1A26),
    surface: Color(0xFF162838),
    line: Color(0xFF2A4053),
    ink: Color(0xFFEDF3F8),
    muted: Color(0xFF9FB4C6),
    running: Color(0xFF4FD394),
    fault: Color(0xFFFF8277),
    caution: Color(0xFFF2B650),
    well: Color(0xFF1E3446),
    runningWell: Color(0xFF173E37),
    faultWell: Color(0xFF4A2730),
  );

  /// The band across the top, the same in both themes. Text on it is white.
  static const bandNormal = Color(0xFF17456B);
  static const bandFault = Color(0xFFB0201A);
  static const bandNoContact = Color(0xFF4A5661);

  final Color ground;
  final Color surface;
  final Color line;
  final Color ink;
  final Color muted;
  final Color running;
  final Color fault;
  final Color caution;

  /// Behind a pump: at rest, running and tripped.
  final Color well;
  final Color runningWell;
  final Color faultWell;

  @override
  Tones copyWith() => this;

  @override
  Tones lerp(Tones? other, double t) => t < 0.5 ? this : other ?? this;
}

extension TonesOf on BuildContext {
  Tones get tones => Theme.of(this).extension<Tones>()!;
}

bool _isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

/// The button that changes the theme names what it switches to.
String themeSwitchLabel(BuildContext context) => _isDark(context) ? 'Light theme' : 'Dark theme';

IconData themeSwitchIcon(BuildContext context) =>
    _isDark(context) ? Icons.light_mode_outlined : Icons.dark_mode_outlined;

ThemeData buildTheme(Brightness brightness) {
  final tones = brightness == Brightness.dark ? Tones.dark : Tones.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: Tones.bandNormal,
    brightness: brightness,
  ).copyWith(
    primary: brightness == Brightness.dark ? const Color(0xFF9CCBF2) : Tones.bandNormal,
    onPrimary: brightness == Brightness.dark ? const Color(0xFF0D1A26) : Colors.white,
    surface: tones.surface,
    onSurface: tones.ink,
    onSurfaceVariant: tones.muted,
    error: tones.fault,
    outline: tones.muted,
    outlineVariant: tones.line,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: tones.ground,
    extensions: [tones],
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 17, height: 1.35),
      bodyMedium: TextStyle(fontSize: 16, height: 1.35),
    ).apply(bodyColor: tones.ink, displayColor: tones.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: shape,
        textStyle: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tones.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: tones.muted),
      ),
    ),
  );
}
