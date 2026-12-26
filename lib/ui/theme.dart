/// Tema escuro, verde tabuleiro. Os fundos puxam para o verde da marca.
library;

import 'package:flutter/material.dart';

const background = Color(0xff10160e);
const surface = Color(0xff1c2519);
const raised = Color(0xff2a3625);
const text = Color(0xfff4f5f2);
const muted = Color(0xffa6b2a1);
const brand = Color(0xff98d34d);
const onBrand = Color(0xff0f1d07);
const bad = Color(0xffff6b5f);
const good = Color(0xff4bd98a);
const warn = Color(0xffffc247);
const tipGreen = Color(0xffc8ff3d); // só o "i" das dicas

ThemeData theme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.dark).copyWith(
      primary: brand,
      onPrimary: onBrand,
      surface: background,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surface,
      surfaceContainerHighest: raised,
      onSurface: text,
      secondaryContainer: raised,
      onSecondaryContainer: text,
      error: bad,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: background,
    cardTheme: const CardThemeData(color: surface, margin: EdgeInsets.only(bottom: 8)),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: raised,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
  );
}
