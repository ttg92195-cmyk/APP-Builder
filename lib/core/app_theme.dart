/// Shared ThemeData builders: the forge shell UI and per-mini-app runtime.
library;

import 'package:flutter/material.dart';

import '../models/models.dart';
import 'constants.dart';
import 'json_utils.dart';

const Color kBackgroundColor = Color(0xFF0A0A0A);
const Color kCardColor = Color(0xFF141419);
const Color kAccentColor = Color(0xFF00E5FF);
const Color kDimTextColor = Color(0xFF9CA3AF);
const Color kBorderColor = Color(0xFF232329);

/// Parses '#RRGGBB' into an opaque [Color] with a safe fallback.
Color parseAccent(String hex, {String fallback = kDefaultAccentHex}) {
  final normalized = normalizeHexColor(hex, fallback);
  final value = int.tryParse(normalized.substring(1), radix: 16) ?? 0x00E5FF;
  return Color(0xFF000000 | value);
}

/// Dark-first theme for the MiniAppForge shell (library, wizard, editors).
ThemeData buildForgeTheme() {
  final scheme =
      ColorScheme.fromSeed(seedColor: kAccentColor, brightness: Brightness.dark);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBackgroundColor,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: Colors.white,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.white,
        letterSpacing: 0.2,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Theme for a running mini-app, driven by its own package meta.
ThemeData buildRuntimeTheme(MiniAppTheme theme) {
  final accent = parseAccent(theme.accentHex);
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: theme.dark ? Brightness.dark : Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: theme.dark ? kBackgroundColor : Colors.white,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: theme.dark ? Colors.white : Colors.black,
    ),
  );
}
