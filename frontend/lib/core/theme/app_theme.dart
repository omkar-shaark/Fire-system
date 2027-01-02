import 'package:flutter/material.dart';

import 'palette.dart';

const tabular = [FontFeature.tabularFigures()];

ThemeData buildAppTheme(Palette p) {
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accent,
    onPrimary: p.background,
    primaryContainer: p.surfaceRaised,
    onPrimaryContainer: p.text,
    secondary: p.accent,
    onSecondary: p.background,
    secondaryContainer: p.surfaceRaised,
    onSecondaryContainer: p.text,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.textSecondary,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surfaceSecondary,
    surfaceContainerHigh: p.surfaceSecondary,
    surfaceContainerHighest: p.surfaceRaised,
    error: p.criticalText,
    onError: p.background,
    outline: p.border,
    outlineVariant: p.border,
  );
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Palette.radiusSmall),
    borderSide: BorderSide(color: color, width: width),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Palette.radiusSmall));
  const label = TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600);

  /// A visible ring around whatever the keyboard has reached.
  WidgetStateProperty<BorderSide> ring(BorderSide normal) => WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.focused) ? BorderSide(color: p.accent, width: 2) : normal,
  );
  return ThemeData(
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    brightness: p.brightness,
    colorScheme: scheme,
    extensions: [p],
    fontFamily: 'Inter',
    scaffoldBackgroundColor: p.background,
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    splashFactory: InkRipple.splashFactory,
    hoverColor: p.text.withValues(alpha: 0.04),
    focusColor: p.accent.withValues(alpha: 0.22),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 14, height: 1.45),
      bodyLarge: TextStyle(fontSize: 15, height: 1.45),
    ).apply(bodyColor: p.text, displayColor: p.text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceSecondary,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      labelStyle: TextStyle(color: p.textSecondary),
      errorStyle: TextStyle(color: p.criticalText, fontSize: 13),
      enabledBorder: border(p.border),
      focusedBorder: border(p.accent, 2),
      errorBorder: border(p.criticalText),
      focusedErrorBorder: border(p.criticalText, 2),
      disabledBorder: border(p.border),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accentFill,
        foregroundColor: Colors.white,
        disabledBackgroundColor: p.surfaceRaised,
        minimumSize: const Size(64, 48),
        shape: shape,
        textStyle: label.copyWith(fontSize: 15),
      ).copyWith(side: ring(BorderSide.none)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        minimumSize: const Size(64, 44),
        shape: shape,
        textStyle: label,
      ).copyWith(side: ring(BorderSide(color: p.border))),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        shape: shape,
        textStyle: label,
      ).copyWith(side: ring(BorderSide.none)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.textSecondary,
        iconSize: 20,
        minimumSize: const Size(40, 40),
        shape: shape,
      ).copyWith(side: ring(BorderSide.none)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16, vertical: 14)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: WidgetStatePropertyAll(shape),
        side: WidgetStatePropertyAll(BorderSide(color: p.border)),
        textStyle: const WidgetStatePropertyAll(label),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? p.surfaceRaised : p.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? p.text : p.textSecondary,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.surfaceRaised,
      side: BorderSide(color: p.border),
      shape: shape,
      checkmarkColor: p.accent,
      labelStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: p.text,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 350),
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.border),
      ),
      textStyle: TextStyle(fontFamily: 'Inter', color: p.text, fontSize: 12.5),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surfaceRaised,
      contentTextStyle: TextStyle(fontFamily: 'Inter', color: p.text, fontSize: 14),
    ),
  );
}
