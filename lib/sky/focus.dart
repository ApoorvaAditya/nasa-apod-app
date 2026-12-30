import 'package:flutter/material.dart';
import 'package:nasa_apod_app/theme/tokens.dart';

/// The night on screen and the accent its picture gives the app.
class DayFocus with ChangeNotifier {
  DateTime? _date;
  Color _accent = Sky.hAlpha;

  DateTime? get date => _date;
  Color get accent => _accent;

  void show(DateTime date) {
    if (_date == date) return;
    _date = date;
    notifyListeners();
  }

  void setAccent(DateTime forDate, Color accent) {
    if (forDate != _date || accent == _accent) return;
    _accent = accent;
    notifyListeners();
  }
}

const List<String> monthAbbr = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

/// "DEC 29"
String dateMark(DateTime d) => '${monthAbbr[d.month - 1]} ${d.day.toString().padLeft(2, '0')}';

/// Reads an APOD day out of a link to it, on science.nasa.gov or the classic site.
DateTime? apodDateFromUrl(String url) {
  final Match? m = RegExp(r'image-article/apod-(\d{4})-([a-z]+)-(\d{1,2})-').firstMatch(url);
  if (m != null) {
    const List<String> names = [
      'january',
      'february',
      'march',
      'april',
      'may',
      'june',
      'july',
      'august',
      'september',
      'october',
      'november',
      'december',
    ];
    final int month = names.indexOf(m.group(2)!) + 1;
    if (month > 0) return DateTime(int.parse(m.group(1)!), month, int.parse(m.group(3)!));
  }
  final Match? c = RegExp(r'apod\.nasa\.gov/apod/ap(\d{2})(\d{2})(\d{2})\.html').firstMatch(url);
  if (c != null) {
    final int yy = int.parse(c.group(1)!);
    return DateTime(yy >= 95 ? 1900 + yy : 2000 + yy, int.parse(c.group(2)!), int.parse(c.group(3)!));
  }
  return null;
}
