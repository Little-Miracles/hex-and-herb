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
