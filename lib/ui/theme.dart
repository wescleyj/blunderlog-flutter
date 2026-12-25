/// Tema escuro, verde tabuleiro (as mesmas cores da versão web).
library;

import 'package:flutter/material.dart';

const background = Color(0xff151716);
const surface = Color(0xff222523);
const raised = Color(0xff2e322f);
const text = Color(0xfff4f5f2);
const muted = Color(0xffa5ada6);
const brand = Color(0xff8fc54a);
const onBrand = Color(0xff11180a);
const bad = Color(0xffff6b5f);
const good = Color(0xff4bd98a);
const warn = Color(0xffffc247);

ThemeData theme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.dark).copyWith(
      primary: brand,
      onPrimary: onBrand,
      surface: background,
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
