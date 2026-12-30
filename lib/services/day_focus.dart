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
