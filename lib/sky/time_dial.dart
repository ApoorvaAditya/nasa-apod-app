import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nasa_apod_app/theme/tokens.dart';

/// A ruler of days from [first] to [last]: one tick a day, taller at each month,
/// full height at each year. Drag it to move through time; it reports every day it
/// passes ([onDay]) and the day it comes to rest on ([onSettle]).
class TimeDial extends StatefulWidget {
  const TimeDial({
    super.key,
    required this.first,
    required this.last,
    required this.initial,
    required this.accent,
    required this.onDay,
    required this.onSettle,
  });

  final DateTime first, last, initial;
  final Color accent;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<DateTime> onSettle;

  @override
  State<TimeDial> createState() => TimeDialState();
}

class TimeDialState extends State<TimeDial> {
  static const double px = 6; // width of one day
  late final ScrollController _ctrl;
  int _lastDay = -1;
  bool _dragging = false;
  Timer? _settle;

  int get _days => widget.last.difference(widget.first).inDays;
  DateTime _dayAt(int i) => DateTime(widget.first.year, widget.first.month, widget.first.day + i);
  int _indexOf(DateTime d) => d.difference(widget.first).inDays.clamp(0, _days);

  @override
  void initState() {
    super.initState();
    _ctrl = ScrollController(initialScrollOffset: _indexOf(widget.initial) * px);
    _lastDay = _indexOf(widget.initial);
    _ctrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _settle?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  /// Moves the ruler to [date] without reporting it (used when the pager moves).
  void showDate(DateTime date) {
    if (_dragging || !_ctrl.hasClients) return;
    _lastDay = _indexOf(date);
    _ctrl.animateTo(_lastDay * px, duration: Motion.swap, curve: Motion.easeOut);
  }

  void _onScroll() {
    if (!_dragging) return;
    final int i = (_ctrl.offset / px).round().clamp(0, _days);
    if (i == _lastDay) return;
    final DateTime d = _dayAt(i);
    final DateTime prev = _dayAt(_lastDay < 0 ? i : _lastDay);
    if (d.year != prev.year) {
      HapticFeedback.mediumImpact();
    } else if (d.month != prev.month) {
      HapticFeedback.selectionClick();
    }
    _lastDay = i;
    widget.onDay(d);
  }

  bool _onNotification(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _dragging = true;
      _settle?.cancel();
    } else if (n is ScrollEndNotification && _dragging) {
      _settle?.cancel();
      _settle = Timer(const Duration(milliseconds: 120), () {
        _dragging = false;
        final int i = (_ctrl.offset / px).round().clamp(0, _days);
        _lastDay = i;
        widget.onSettle(_dayAt(i));
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: LayoutBuilder(
        builder: (context, box) {
          final double side = box.maxWidth / 2 - px / 2;
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                  stops: [0, .2, .8, 1],
                ).createShader(r),
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onNotification,
                  child: ListView.builder(
                    controller: _ctrl,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: side),
                    itemExtent: px,
                    itemCount: _days + 1,
                    itemBuilder: (_, i) => _Tick(day: _dayAt(i)),
                  ),
                ),
              ),
              IgnorePointer(
                child: Container(
                  width: 3,
                  height: 54,
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: widget.accent,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: [BoxShadow(color: widget.accent, blurRadius: 14)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final bool year = day.month == 1 && day.day == 1;
    final bool month = day.day == 1;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: 2,
        height: year ? 34 : (month ? 22 : 14),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: year ? 1 : (month ? .6 : .33)),
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}
