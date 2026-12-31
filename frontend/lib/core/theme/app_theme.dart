import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData buildAppTheme() {
  const scheme = ColorScheme.light(
    primary: Tokens.accent,
    onPrimary: Tokens.onStrong,
    secondary: Tokens.accent,
    onSecondary: Tokens.onStrong,
    secondaryContainer: Tokens.surfaceElevated,
    onSecondaryContainer: Tokens.text,
    surface: Tokens.surface,
    onSurface: Tokens.text,
    onSurfaceVariant: Tokens.textSecondary,
    surfaceContainerHighest: Tokens.surfaceElevated,
    error: Tokens.fault,
    onError: Tokens.onStrong,
    outline: Tokens.border,
    outlineVariant: Tokens.border,
  );
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Tokens.radiusSmall),
    borderSide: BorderSide(color: color),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: Tokens.background,
    dividerColor: Tokens.border,
    splashFactory: InkRipple.splashFactory,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Tokens.surfaceSecondary,
      isDense: true,
      labelStyle: const TextStyle(color: Tokens.textSecondary),
      enabledBorder: border(Tokens.border),
      focusedBorder: border(Tokens.accent),
      errorBorder: border(Tokens.fault),
      focusedErrorBorder: border(Tokens.fault),
      disabledBorder: border(Tokens.border),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusSmall),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Tokens.text,
        side: const BorderSide(color: Tokens.border),
        minimumSize: const Size(64, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusSmall),
        ),
      ),
    ),
  );
}

