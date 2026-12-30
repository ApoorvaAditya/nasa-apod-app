import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours: an observatory's dark, with the Hubble palette's emission lines as accents.
abstract final class Sky {
  static const void_ = Color(0xFF05060A); // ground
  static const deep = Color(0xFF0C0F18); // sheets, bars
  static const panel = Color(0xFF141A26); // buttons, cards
  static const line = Color(0xFF253044); // hairlines
  static const ink = Color(0xFFEEF2F8); // text
  static const dim = Color(0xFF9AA6BB); // secondary text
  static const hAlpha = Color(0xFFFF4D3D); // action, needle (default accent)
  static const oIII = Color(0xFF3EE0D0); // links, progress
  static const sII = Color(0xFFFFB84A); // saved, logbook
}

abstract final class Space {
  static const xs = 4.0, s = 8.0, m = 12.0, l = 16.0, xl = 20.0, xxl = 32.0, huge = 56.0;
}

abstract final class Radii {
  static const thumb = 10.0, button = 14.0, card = 22.0, sheet = 26.0, pill = 999.0;
}

abstract final class Motion {
  static const tick = Duration(milliseconds: 90);
  static const swap = Duration(milliseconds: 420);
  static const sheet = Duration(milliseconds: 520);
  static const accent = Duration(milliseconds: 600);
  static const easeOut = Cubic(0.16, 1, 0.3, 1);
  static const spring = SpringDescription(mass: 1, stiffness: 420, damping: 32);
}

/// Big Shoulders for dates and titles, Inter for everything that's read.
TextStyle display(double size, {FontWeight weight = FontWeight.w900, Color color = Sky.ink, double height = .9}) =>
    GoogleFonts.bigShoulders(fontSize: size, fontWeight: weight, color: color, height: height);

TextTheme skyText() {
  final TextStyle inter = GoogleFonts.inter(color: Sky.ink);
  return TextTheme(
    displayLarge: display(96),
    displayMedium: display(64),
    headlineMedium: display(34, weight: FontWeight.w700, height: 1),
    titleMedium: inter.copyWith(fontWeight: FontWeight.w600, fontSize: 17, height: 1.3),
    bodyLarge: inter.copyWith(fontSize: 16, height: 1.55),
    bodyMedium: inter.copyWith(fontSize: 14, height: 1.5),
    labelMedium: inter.copyWith(
      fontWeight: FontWeight.w500,
      fontSize: 13,
      height: 1.2,
      color: Sky.dim,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

ThemeData skyTheme() {
  final TextTheme text = skyText();
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Sky.void_,
    canvasColor: Sky.void_,
    colorScheme: const ColorScheme.dark(
      surface: Sky.deep,
      primary: Sky.hAlpha,
      secondary: Sky.oIII,
      tertiary: Sky.sII,
      onSurface: Sky.ink,
      outline: Sky.line,
    ),
    textTheme: text,
    primaryTextTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: Sky.void_,
      foregroundColor: Sky.ink,
      elevation: 0,
      titleTextStyle: display(28, weight: FontWeight.w700, height: 1),
    ),
    iconTheme: const IconThemeData(color: Sky.ink),
    dividerColor: Sky.line,
    snackBarTheme: const SnackBarThemeData(backgroundColor: Sky.panel, contentTextStyle: TextStyle(color: Sky.ink)),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.transparent),
  );
}
