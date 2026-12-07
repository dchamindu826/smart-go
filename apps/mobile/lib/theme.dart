import 'package:flutter/material.dart';

/// LUMI brand colours: white as the main colour, blue for buses, pink–purple for trains.
class Brand {
  static const cyan = Color(0xFF00AEEF);
  static const blue = Color(0xFF1B63B5);
  static const navy = Color(0xFF2E3192);
  static const pink = Color(0xFFEC2A7A);
  static const purple = Color(0xFF8E44A0);
  static const ink = Color(0xFF0B1640);
  static const ok = Color(0xFF0B7A3E);
  static const warn = Color(0xFFA0650A);
  static const bad = Color(0xFFC0342A);

  static const busGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cyan, blue, navy],
    stops: [0, 0.55, 1],
  );

  static const trainGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [pink, purple],
  );
}

/// Colours that change between light and dark mode.
class Palette {
  const Palette({
    required this.bg,
    required this.card,
    required this.cardStrong,
    required this.line,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.brandText,
    required this.trainText,
  });

  final Color bg;
  final Color card;
  final Color cardStrong;
  final Color line;
  final Color ink;
  final Color ink2;
  final Color ink3;
  final Color brandText;
  final Color trainText;

  static const light = Palette(
    bg: Color(0xFFFFFFFF),
    card: Color(0xFFF6F8FC),
    cardStrong: Color(0xFFFFFFFF),
    line: Color(0xFFE1E6EF),
    ink: Color(0xFF0B1640),
    ink2: Color(0xFF4A5578),
    ink3: Color(0xFF6B7594),
    brandText: Brand.blue,
    trainText: Brand.purple,
  );

  static const dark = Palette(
    bg: Color(0xFF050817),
    card: Color(0xFF111833),
    cardStrong: Color(0xFF161E3F),
    line: Color(0x2EFFFFFF),
    ink: Color(0xFFEEF2FF),
    ink2: Color(0xFFA9B4D8),
    ink3: Color(0xFF7783AA),
    brandText: Color(0xFF4CC3F7),
    trainText: Color(0xFFD08BE6),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

ThemeData buildTheme({required bool dark, required String lang}) {
  final p = dark ? Palette.dark : Palette.light;
  // Fonts are bundled in assets/fonts, so they work offline and on the first launch.
  // Abhaya Libre covers both Sinhala and Latin, so Sinhala mode uses it everywhere;
  // English mode falls back to it for any Sinhala text, such as the language switch.
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Brand.blue,
      brightness: dark ? Brightness.dark : Brightness.light,
    ),
    scaffoldBackgroundColor: p.bg,
    fontFamily: lang == 'si' ? Fonts.sinhala : Fonts.body,
    fontFamilyFallback: const [Fonts.sinhala],
  );
  return base.copyWith(textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink));
}

/// Font families declared in pubspec.yaml.
class Fonts {
  static const body = 'Archivo';
  static const heading = 'Poppins';
  static const sinhala = 'AbhayaLibre';
}

/// Heading style: Poppins in English, Abhaya Libre in Sinhala.
TextStyle headingStyle(String lang, {double size = 22, Color? color, FontWeight weight = FontWeight.w700}) {
  final si = lang == 'si';
  return TextStyle(
    fontFamily: si ? Fonts.sinhala : Fonts.heading,
    fontFamilyFallback: const [Fonts.sinhala],
    fontSize: si ? size + 2 : size,
    fontWeight: weight,
    color: color,
    height: 1.25,
  );
}
