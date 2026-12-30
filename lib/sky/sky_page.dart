import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/screens/image_screen.dart';
import 'package:nasa_apod_app/screens/night_stack.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/services/day_focus.dart';
import 'package:nasa_apod_app/services/home_widget_service.dart';
import 'package:nasa_apod_app/sky/caption_sheet.dart';
import 'package:nasa_apod_app/sky/day_view.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/sky/spectrum.dart';
import 'package:nasa_apod_app/sky/time_dial.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils.dart';
import 'package:nasa_apod_app/utils/dates.dart';
import 'package:provider/provider.dart';

/// Tonight and the archive on one page. It opens on tonight's picture; swipe
/// sideways for other nights, drag the time dial to travel further, or zoom out to
/// the spectrum of every night and tap one to fall back into it.
class SkyPage extends StatefulWidget {
  const SkyPage({super.key});

  @override
  State<SkyPage> createState() => SkyPageState();
}

class SkyPageState extends State<SkyPage> {
  final PageController _pages = PageController();
  final GlobalKey<TimeDialState> _dial = GlobalKey<TimeDialState>();
  bool _spectrum = false;
  bool _dialUp = false;
  DateTime? _scrub;
  Timer? _dialHide;
  int _index = 0;

  Archive get _archive => context.read<Archive>();

  @override
  void dispose() {
    _dialHide?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// Shows [date] (from the Logbook, a link or the spectrum).
  void goTo(DateTime date) {
    final int i = _archive.indexOf(date).clamp(0, _archive.dayCount - 1);
    setState(() => _spectrum = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pages.hasClients) _pages.jumpToPage(i);
      _onPage(i);
    });
  }

  void _onPage(int i) {
    _index = i;
    final Archive a = _archive;
    final DateTime d = a.dateAt(i);
    final DayFocus focus = context.read<DayFocus>();
    focus.show(d);
    _dial.currentState?.showDate(d);
    a.day(d).then((m) async {
      if (m == null) return;
      if (d == a.latest) updateHomeWidget(m);
      final Color c = await a.accentFor(d, m.displayImageUrl);
      focus.setAccent(d, c);
    }).catchError((Object _) {});
    // Load the nights either side, so a swipe lands on a picture.
    for (final int j in [i - 1, i + 1]) {
      if (j >= 0 && j < a.dayCount) a.day(a.dateAt(j)).catchError((Object _) => null);
    }
  }

  void _raiseDial() {
    setState(() => _dialUp = true);
    _armDialHide();
  }

  void _armDialHide() {
    _dialHide?.cancel();
    // not-a-token: how long the dial stays up untouched, not an animation.
    _dialHide = Timer(const Duration(seconds: 4), () {
      if (mounted && _scrub == null) setState(() => _dialUp = false);
    });
  }

  void _openPicture(SpaceMedia m) {
    if (m.type == 'image') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImageScreen(spaceMedia: m, index: _index)));
    } else {
      Utils.launchURL(m.url);
    }
  }

  void _openSameNight(DateTime d) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: Motion.stack,
        pageBuilder: (_, __, ___) => NightStackScreen(month: d.month, day: d.day, onOpen: goTo),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
              scale: Tween(begin: .9, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Motion.easeOut)),
              child: child),
        ),
      ),
    );
  }

  void _openCaption(SpaceMedia m) {
    showCaptionSheet(context, media: m, onViewer: () => _openPicture(m), onOpenDay: goTo);
  }

  @override
  Widget build(BuildContext context) {
    final Archive a = context.watch<Archive>();
    final Color accent = context.watch<DayFocus>().accent;
    if (!a.ready) return const _Splash();
    if (context.read<DayFocus>().date == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onPage(_index));
    }
    final bool onLatest = _index == 0;

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: Motion.swap,
          switchInCurve: Motion.easeOut,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(anim), child: child),
          ),
          child: _spectrum
              ? SpectrumView(key: const ValueKey('spectrum'), archive: a, accent: accent, onOpen: goTo)
              : PageView.builder(
                  key: const ValueKey('pager'),
                  controller: _pages,
                  reverse: true, // newest on the right, older nights to the left
                  itemCount: a.dayCount,
                  onPageChanged: _onPage,
                  itemBuilder: (_, i) => DayView(
                    date: a.dateAt(i),
                    isLatest: i == 0,
                    onOpenPicture: _openPicture,
                    onOpenCaption: _openCaption,
                    onSameNight: () => _openSameNight(a.dateAt(i)),
                  ),
                ),
        ),
        // Scrubbing: the year takes the screen and the sky behind turns to that night's colour.
        if (_scrub != null) _ScrubOverlay(date: _scrub!, archive: a),
        // Top chips.
        Positioned(
          top: MediaQuery.of(context).padding.top + Space.s,
          left: Space.l,
          right: Space.l,
          child: Row(
            children: [
              if (!_spectrum && !onLatest)
                Chip2(label: 'Tonight', icon: Icons.chevron_right, onTap: () => goTo(a.latest)),
              const Spacer(),
              Chip2(
                label: _spectrum ? 'Close archive' : 'Archive',
                icon: _spectrum ? Icons.close : Icons.grid_view_rounded,
                filled: _spectrum ? accent.withValues(alpha: .85) : null,
                onTap: () {
                  if (_spectrum) {
                    goTo(a.dateAt(_index)); // back to the night you left
                  } else {
                    setState(() {
                      _spectrum = true;
                      _dialUp = false;
                    });
                  }
                },
              ),
            ],
          ),
        ),
        // The time dial, raised from the strip above the tab bar.
        if (!_spectrum)
          Positioned(
            left: 0,
            right: 0,
            bottom: 86,
            child: AnimatedSwitcher(
              duration: Motion.tick * 3,
              child: _dialUp
                  ? Listener(
                      key: const ValueKey('dial'),
                      onPointerDown: (_) => _dialHide?.cancel(),
                      onPointerUp: (_) => _armDialHide(),
                      child: TimeDial(
                        key: _dial,
                        first: a.first,
                        last: a.latest,
                        initial: a.dateAt(_index),
                        accent: accent,
                        onDay: (d) => setState(() => _scrub = d),
                        onSettle: (d) {
                          setState(() => _scrub = null);
                          goTo(d);
                          _armDialHide();
                        },
                      ),
                    )
                  : GestureDetector(
                      key: const ValueKey('handle'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _raiseDial,
                      onHorizontalDragStart: (_) => _raiseDial(),
                      child: SizedBox(
                        height: Sizes.dial,
                        child: Center(
                          child: Chip2(label: 'Travel through time', icon: Icons.linear_scale_rounded),
                        ),
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

class _ScrubOverlay extends StatelessWidget {
  const _ScrubOverlay({required this.date, required this.archive});
  final DateTime date;
  final Archive archive;

  @override
  Widget build(BuildContext context) {
    final SpaceMedia? m = archive.cached(date);
    final Color field = archive.colorOf(date) ?? Sky.deep;
    return IgnorePointer(
      child: AnimatedContainer(
        duration: Motion.tick,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [field.withValues(alpha: .9), Sky.void_],
          ),
        ),
        padding: EdgeInsets.fromLTRB(Space.xl, MediaQuery.of(context).padding.top + 100, Space.xl, 0),
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${date.year}', style: display(Display.year)),
            Text(dateMark(date), style: display(Display.heading, color: Sky.oIII)),
            if (m != null) ...[
              const SizedBox(height: Space.s),
              Text(m.title, style: displayTitle(Display.cardTitle)),
            ],
            if (archive.missing.contains(date)) ...[
              const SizedBox(height: Space.s),
              Text('No picture this night', style: Theme.of(context).textTheme.labelMedium),
            ],
          ],
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: .2, end: 1),
        duration: Motion.splash,
        builder: (_, v, __) => Container(
          width: Sizes.splashDot,
          height: Sizes.splashDot,
          decoration: BoxDecoration(
            color: Sky.ink,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Sky.ink.withValues(alpha: v), blurRadius: 24 * v, spreadRadius: 4 * v)],
          ),
        ),
      ),
    );
  }
}
