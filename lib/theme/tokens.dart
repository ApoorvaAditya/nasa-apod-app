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
  static const disabled = Color(0xFF424242); // switched-off rows of the older settings
  static const hAlpha = Color(0xFFFF4D3D); // action, needle (default accent)
  static const oIII = Color(0xFF3EE0D0); // links, progress
  static const sII = Color(0xFFFFB84A); // saved, logbook
}

/// Gaps and padding. [gap] sits between a dot or an icon and its word; [ms]
/// is the padding of the older buttons; [listEnd] keeps the end of a list clear
/// of the dial and the tab bar.
abstract final class Space {
  static const xxs = 2.0, tick = 3.0, xs = 4.0, gap = 6.0, s = 8.0, ms = 10.0, m = 12.0, l = 16.0;
  static const xl = 20.0, xxl = 32.0, huge = 56.0, listEnd = 120.0;
}

abstract final class Radii {
  static const hair = 1.0, needle = 2.0, handle = 3.0, strip = 4.0, thumb = 10.0, panel = 12.0;
  static const button = 14.0, card = 22.0, sheet = 26.0, pill = 999.0;
}

/// Icons, controls and the parts of the dial and the viewer.
abstract final class Sizes {
  // Icons.
  static const iconXs = 14.0, iconSm = 16.0, iconMd = 18.0, iconLg = 20.0, play = 40.0;
  // Controls and rows.
  static const tabBar = 58.0, dial = 70.0, action = 52.0, searchThumb = 52.0, playButton = 76.0;
  static const yearColumn = 76.0, countColumn = 36.0, yearStrip = 18.0, dot = 8.0, splashDot = 6.0;
  static const progress = 2.0, preview = 300.0;
  // The caption sheet's handle.
  static const handleWidth = 40.0, handleHeight = 5.0;
  // The dial: one day is [day] wide; ticks for a day, a month and a year.
  static const day = 6.0, tickWidth = 2.0, tickDay = 14.0, tickMonth = 22.0, tickYear = 34.0;
  static const needleWidth = 3.0, needleHeight = 54.0;
  // The loupes: the viewer's, lifted above the finger so it isn't hidden, and
  // the spectrum's.
  static const loupe = 140.0, loupeLift = 110.0, spectrumLoupeRadius = 60.0;
}

/// Lines and edges.
abstract final class Strokes {
  static const divider = 1.0, accent = 2.0, ring = 3.0;
}

/// Shadows and how high things stand.
abstract final class Depth {
  static const raised = 10.0, glow = 14.0;

  /// Under a loupe.
  static const lifted = BoxShadow(color: Color(0xAA000000), blurRadius: 30, offset: Offset(0, 10));
}

/// Sizes of the display face (Big Shoulders), by what they set.
abstract final class Display {
  static const year = 120.0, day = 86.0, heading = 44.0, date = 40.0, title = 30.0, viewer = 28.0;
  static const sheetTitle = 26.0, cardTitle = 24.0, rowTitle = 20.0, month = 18.0, logbook = 14.0, mark = 12.0;

  /// Line height of a title: exactly the font size.
  static const solid = 1.0;
}

/// Sizes of the reading face (Inter) outside the text theme.
abstract final class TextSize {
  static const tab = 11.0, label = 12.0, body = 16.0, heading = 20.0, title = 22.0;
}

abstract final class Motion {
  static const tick = Duration(milliseconds: 90);
  static const swap = Duration(milliseconds: 420);
  static const sheet = Duration(milliseconds: 520);
  static const accent = Duration(milliseconds: 600);
  static const stack = Duration(milliseconds: 650);
  static const splash = Duration(milliseconds: 900);
  static const easeOut = Cubic(0.16, 1, 0.3, 1);
  static const spring = SpringDescription(mass: 1, stiffness: 420, damping: 32);
}

/// Big Shoulders for dates and titles, Inter for everything that's read.
TextStyle display(double size, {FontWeight weight = FontWeight.w900, Color color = Sky.ink, double height = .9}) =>
    GoogleFonts.bigShoulders(fontSize: size, fontWeight: weight, color: color, height: height);

/// A title in the display face: bold, on one solid line.
TextStyle displayTitle(double size) => display(size, weight: FontWeight.w700, height: Display.solid);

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
