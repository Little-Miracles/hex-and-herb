
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Named color constants for the Hex & Herb palette.
class HexColors {
  HexColors._();

  static const Color darkPurple = Color(0xFF2D1B4E);
  static const Color orange     = Color(0xFFFF8C00);
  static const Color yellow     = Color(0xFFFFD700);
  static const Color teal       = Color(0xFF008080);
  static const Color blue       = Color(0xFF4169E1);
  static const Color green      = Color(0xFF228B22);

  // ── Halloween palette ──────────────────────────────────────────────────────
  /// Near-black background.
  static const Color nearBlack = Color(0xFF0E0B14);

  /// Deep purple (same value as [darkPurple]).
  static const Color deepPurple = Color(0xFF2D1B4E);

  /// Ghostly blue-teal glow, like the library ghosts.
  static const Color ghostGlow    = Color(0xFF7FE9E0);
  static const Color ghostGlowDim = Color(0xFF3FB8B0);

  /// Night mist of the road (blue-grey) and the dark swirl after the storm.
  static const Color nightMist    = Color(0xFF28324A);
  static const Color swirlBlue    = Color(0xFF0B1230);

  // ── Silver (moved here from the title screen) ───────────────────────────────
  static const Color silver       = Color(0xFFD0D0DC);
  static const Color silverBright = Color(0xFFE8E8E8);
  static const Color silverMid    = Color(0xFFB0B0B8);
  static const Color silverDark   = Color(0xFF606068);

  // Scroll/book surfaces: warm parchment with readable dark-brown ink,
  // plus a golden glow kept defined for backwards compatibility (unused in UI).
  static const Color parchment     = Color(0xFFF2E2C2);
  static const Color parchmentDark = Color(0xFF3A2A16);
  static const Color goldenGlow    = Color(0xFFFFCB4D);

  /// Dark-brown ink for page/scroll text (alias of [parchmentDark]).
  static const Color ink = Color(0xFF3A2A16);

  // ── Shared text styles ──────────────────────────────────────────────────────

  /// Page/scroll text: Cormorant Garamond, semi-bold, dark-brown ink.
  static TextStyle inkText({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? height,
  }) {
    return GoogleFonts.cormorantGaramond(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? ink,
      height: height,
    );
  }

  /// Button label: Pirata One with a Cormorant Garamond fallback so Cyrillic
  /// and Polish translated labels still render.
  static TextStyle buttonLabel({double fontSize = 24, Color? color}) {
    // cormorantGaramond() registers the family and returns its font family.
    final String fallback = GoogleFonts.cormorantGaramond().fontFamily!;
    return GoogleFonts.pirataOne(
      textStyle: TextStyle(
        fontSize: fontSize,
        color: color ?? silver,
        letterSpacing: 2.0,
      ),
    ).copyWith(fontFamilyFallback: <String>[fallback]);
  }
}

/// Returns the app-wide [ThemeData] for Hex & Herb.
/// Uses [GoogleFonts.latoTextTheme] for the body font family.
ThemeData hexTheme(BuildContext context) {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: HexColors.darkPurple,
      brightness: Brightness.dark,
    ),
    textTheme: GoogleFonts.latoTextTheme(
      Theme.of(context).textTheme,
    ),
    useMaterial3: true,
  );
}
