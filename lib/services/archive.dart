import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nasa_apod_app/constants.dart';
import 'package:nasa_apod_app/models/day_row.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/services/get_apod.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils/dates.dart';

/// The whole archive as the app knows it: which days exist, each day's entry once
/// loaded, and each day's main colour once worked out from its picture.
///
/// Colours are kept in Hive, so the spectrum fills in as pictures are seen and stays
/// filled. (When the feed gains a colour per day, [colorOf] can read that instead.)
class Archive with ChangeNotifier {
  static const String colorsBoxName = 'colors';

  final Box _colors = Hive.box(colorsBoxName);
  final Map<DateTime, SpaceMedia?> _days = {};
  final Map<DateTime, Future<SpaceMedia?>> _loading = {};
  final Map<int, List<DayRow>> _years = {};

  DateTime first = earliestPossibleDate;
  // not-a-token: yesterday, a date.
    DateTime latest = dayOnly(DateTime.now().subtract(const Duration(days: 1)));
  Set<DateTime> missing = {};
  bool ready = false;
  Object? error;

  Archive() {
    refresh();
  }

  int get dayCount => latest.difference(first).inDays + 1;

  /// Index 0 is the latest day.
  DateTime dateAt(int index) => DateTime(latest.year, latest.month, latest.day - index);
  int indexOf(DateTime date) => DateTime(latest.year, latest.month, latest.day).difference(dayOnly(date)).inDays;

  Future<void> refresh() async {
    try {
      final Map<String, dynamic>? index = await getIndex();
      if (index != null) {
        latest = DateTime.parse(index['latest_date'] as String);
        first = DateTime.parse(index['first_date'] as String);
        missing = ((index['missing_dates'] as List?) ?? const []).map((d) => DateTime.parse(d as String)).toSet();
      }
      error = null;
    } catch (e) {
      error = e;
    }
    ready = true;
    notifyListeners();
  }

  SpaceMedia? cached(DateTime date) => _days[dayOnly(date)];
  bool isLoaded(DateTime date) => _days.containsKey(dayOnly(date));

  Future<SpaceMedia?> day(DateTime date) {
    final DateTime d = dayOnly(date);
    if (_days.containsKey(d)) return Future.value(_days[d]);
    if (missing.contains(d)) return Future.value();
    return _loading[d] ??= getAPOD(date: d).then((m) {
      _days[d] = m;
      _loading.remove(d);
      return m;
    }, onError: (Object e) {
      _loading.remove(d);
      throw e;
    });
  }

  // Year lists, for the spectrum and its loupe.
  List<DayRow>? year(int y) => _years[y];

  /// The years the archive covers, newest first.
  Iterable<int> get yearsNewestFirst sync* {
    for (int y = latest.year; y >= first.year; y--) {
      yield y;
    }
  }

  /// Every day of the years loaded so far, newest first.
  Iterable<DayRow> get rowsNewestFirst sync* {
    for (final int y in yearsNewestFirst) {
      yield* _years[y] ?? const <DayRow>[];
    }
  }

  /// The [column]th day of [year] (0 is January 1), or null when that is past
  /// the year's end or outside the archive.
  DateTime? dayInYear(int year, int column) {
    final DateTime d = DateTime(year, 1, 1 + column);
    if (d.year != year || d.isBefore(first) || d.isAfter(latest)) return null;
    return d;
  }

  Future<void> loadYears() async {
    for (final int y in yearsNewestFirst) {
      if (_years.containsKey(y)) continue;
      try {
        _years[y] = (await getYear(y)).map(DayRow.fromJson).toList();
        notifyListeners();
      } catch (_) {
        // Try again the next time the archive opens.
      }
    }
  }

  // Colours.
  static String _key(DateTime d) => feedDateKey(d);

  Color? colorOf(DateTime date) {
    final int? v = _colors.get(_key(date)) as int?;
    return v == null ? null : Color(v);
  }

  bool hasColor(DateTime date) => _colors.containsKey(_key(date));

  Listenable get colorsListenable => _colors.listenable();

  /// The accent for a day: its picture's main colour, or H-alpha when the picture is
  /// near grey or has none. Cached per day.
  Future<Color> accentFor(DateTime date, String? imageUrl) async {
    final Color? c = colorOf(date) ?? await _extract(date, imageUrl);
    if (c == null || HSLColor.fromColor(c).saturation < .2) return Sky.hAlpha;
    return c;
  }

  /// The picture's main colour, stored as found (greys included) for the spectrum.
  Future<Color?> _extract(DateTime date, String? imageUrl) async {
    if (imageUrl == null) return null;
    try {
      final Color c = await dominantColor(ResizeImage(
        NetworkImage(imageUrl),
        // not-a-token: a small copy to average the colours of, never shown.
        width: 32,
      ));
      await _colors.put(_key(date), c.toARGB32());
      return c;
    } catch (_) {
      return null;
    }
  }

  bool _filling = false;

  /// Works out colours for days that don't have one yet, one small thumbnail at a
  /// time, newest first, while [keepGoing] says the spectrum is on screen.
  Future<void> fillColors(bool Function() keepGoing) async {
    if (_filling) return;
    _filling = true;
    try {
      for (final DayRow row in rowsNewestFirst) {
        if (!keepGoing()) return;
        if (hasColor(row.date) || row.thumbnailUrl == null) continue;
        await _extract(row.date, row.thumbnailUrl);
        // not-a-token: a pause between requests, not an animation.
    await Future<void>.delayed(const Duration(milliseconds: 150));
      }
    } finally {
      _filling = false;
    }
  }
}

/// The colour a picture reads as: an average of its pixels, weighted towards the
/// bright, saturated ones, so a red nebula on black gives red rather than near-black.
Future<Color> dominantColor(ImageProvider provider) async {
  final Completer<ui.Image> done = Completer<ui.Image>();
  final ImageStream stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (ImageInfo info, bool _) {
      if (!done.isCompleted) done.complete(info.image.clone());
      stream.removeListener(listener);
    },
    onError: (Object e, StackTrace? st) {
      if (!done.isCompleted) done.completeError(e, st);
      stream.removeListener(listener);
    },
  );
  stream.addListener(listener);
  // not-a-token: how long to wait for a picture, not an animation.
    final ui.Image image = await done.future.timeout(const Duration(seconds: 20));
  final ByteData? data = await image.toByteData();
  image.dispose();
  if (data == null) throw StateError('no pixels');
  final Uint8List px = data.buffer.asUint8List();
  double r = 0, g = 0, b = 0, total = 0;
  for (int i = 0; i + 3 < px.length; i += 4) {
    final int pr = px[i], pg = px[i + 1], pb = px[i + 2];
    final int mx = pr > pg ? (pr > pb ? pr : pb) : (pg > pb ? pg : pb);
    final int mn = pr < pg ? (pr < pb ? pr : pb) : (pg < pb ? pg : pb);
    final double value = mx / 255;
    final double sat = mx == 0 ? 0 : (mx - mn) / mx;
    final double w = value * value * (0.15 + sat);
    r += pr * w;
    g += pg * w;
    b += pb * w;
    total += w;
  }
  if (total == 0) return Sky.deep;
  return Color.fromARGB(255, (r / total).round(), (g / total).round(), (b / total).round());
}
