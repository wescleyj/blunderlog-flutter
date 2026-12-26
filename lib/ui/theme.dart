/// Tema escuro, verde tabuleiro. Cores, letras, cantos e espaços moram aqui: tela nova usa
/// estes valores (docs/visual.md) em vez de números soltos.
library;

import 'package:flutter/material.dart';

/// Espaços. A margem de toda tela é [l].
abstract final class Gap {
  static const xs = 4.0, s = 8.0, m = 12.0, l = 16.0, xl = 24.0;
  static const page = EdgeInsets.all(l);
}

/// Cantos: 12 no que guarda conteúdo, pílula no que se toca, pequeno nas marcas.
abstract final class Corner {
  static const box = 12.0, mark = 8.0, tiny = 4.0, pill = 999.0;
}

// A paleta normal. Nas telas, prefira `context.colors`, que segue o alto contraste.
const background = Color(0xff10160e);
const surface = Color(0xff1c2519);
const raised = Color(0xff2a3625);
const text = Color(0xfff4f5f2);
const muted = Color(0xffa6b2a1);
const brand = Color(0xff98d34d);
const onBrand = Color(0xff0f1d07);
const bad = Color(0xffff6b5f);
const good = brand; // um verde só nos textos
const warn = Color(0xffffc247);
const tipGreen = Color(0xffc8ff3d); // só o "i" das dicas
const arrowGood = Color(0xff4bd98a); // seta do melhor lance: destaca no tabuleiro verde

/// As cores que mudam com o alto contraste.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.background,
    required this.surface,
    required this.raised,
    required this.text,
    required this.muted,
    required this.brand,
    required this.onBrand,
    required this.bad,
    required this.good,
    required this.warn,
    required this.outline,
    this.high = false,
  });

  final Color background, surface, raised, text, muted, brand, onBrand, bad, good, warn;

  /// Contorno dos blocos; transparente no tema normal.
  final Color outline;
  final bool high;

  static const normal = Palette(
    background: Color(0xff10160e),
    surface: Color(0xff1c2519),
    raised: Color(0xff2a3625),
    text: Color(0xfff4f5f2),
    muted: Color(0xffa6b2a1),
    brand: Color(0xff98d34d),
    onBrand: Color(0xff0f1d07),
    bad: Color(0xffff6b5f),
    good: Color(0xff98d34d),
    warn: Color(0xffffc247),
    outline: Color(0x00000000),
  );

  /// Fundo preto, texto a 7:1 ou mais e blocos contornados.
  static const contrast = Palette(
    background: Color(0xff000000),
    surface: Color(0xff0b0f09),
    raised: Color(0xff232f1d),
    text: Color(0xffffffff),
    muted: Color(0xffdce5d6),
    brand: Color(0xffb4f56a),
    onBrand: Color(0xff000000),
    bad: Color(0xffffa59c),
    good: Color(0xffb4f56a),
    warn: Color(0xffffd466),
    outline: Color(0xff8fa685),
    high: true,
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

extension Colored on BuildContext {
  Palette get colors => Theme.of(this).extension<Palette>() ?? Palette.normal;
}

final normalTheme = theme(Palette.normal);
final contrastTheme = theme(Palette.contrast);

ThemeData theme([Palette c = Palette.normal]) {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.dark).copyWith(
      primary: c.brand,
      onPrimary: c.onBrand,
      surface: c.background,
      surfaceContainerLowest: c.background,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surface,
      surfaceContainerHighest: c.raised,
      onSurface: c.text,
      onSurfaceVariant: c.muted,
      secondaryContainer: c.raised,
      onSecondaryContainer: c.text,
      error: c.bad,
      outline: c.high ? c.outline : null,
    ),
  );
  // Roboto, a letra do Android. Dois pesos (normal e negrito) e cinco tamanhos: 12, 13, 15,
  // 17 e 20.
  final t = base.textTheme;
  final type = t.copyWith(
    titleLarge: t.titleLarge!.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
    titleMedium: t.titleMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
    bodyLarge: t.bodyLarge!.copyWith(fontSize: 17, letterSpacing: 0),
    bodyMedium: t.bodyMedium!.copyWith(fontSize: 15, letterSpacing: 0.1),
    bodySmall: t.bodySmall!.copyWith(fontSize: 13),
    labelLarge: t.labelLarge!.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
    labelSmall: t.labelSmall!.copyWith(fontSize: 12),
  );
  final box = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Corner.box),
    side: c.high ? BorderSide(color: c.outline) : BorderSide.none,
  );
  const sheet = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(Corner.box)),
  );
  return base.copyWith(
    extensions: [c],
    textTheme: type,
    scaffoldBackgroundColor: c.background,
    appBarTheme: AppBarTheme(titleTextStyle: type.titleLarge!.copyWith(color: c.text)),
    cardTheme: CardThemeData(
      color: c.surface,
      margin: const EdgeInsets.only(bottom: Gap.s),
      shape: box,
    ),
    dialogTheme: DialogThemeData(shape: box),
    bottomSheetTheme: const BottomSheetThemeData(shape: sheet),
    // Tudo que se toca é pílula, como os botões e o filtro de cor.
    chipTheme: const ChipThemeData(shape: StadiumBorder()),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Corner.box)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.raised,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.brand,
      linearTrackColor: c.raised,
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(Corner.pill),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
  );
}
