import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/services/day_focus.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils/dates.dart';
import 'package:provider/provider.dart';

/// One night, edge to edge: its colour field first, then the picture, with the
/// date set huge over a scrim at the bottom.
class DayView extends StatelessWidget {
  const DayView({
    super.key,
    required this.date,
    required this.isLatest,
    required this.onOpenPicture,
    required this.onOpenCaption,
    required this.onSameNight,
  });

  final DateTime date;
  final bool isLatest;
  final void Function(SpaceMedia) onOpenPicture;
  final void Function(SpaceMedia) onOpenCaption;

  /// Swipe down: the same night in every year.
  final VoidCallback onSameNight;

  @override
  Widget build(BuildContext context) {
    final Archive archive = context.read<Archive>();
    if (archive.missing.contains(date)) {
      return _Typographic(date: date, title: 'No picture this night', sub: 'APOD skipped this day.');
    }
    return FutureBuilder<SpaceMedia?>(
      future: archive.day(date),
      initialData: archive.cached(date),
      builder: (context, snap) {
        final Color field = archive.colorOf(date) ?? Sky.deep;
        if (snap.hasError) {
          return _Typographic(
            date: date,
            title: "Couldn't load this night",
            sub: 'Check your connection and swipe back to try again.',
          );
        }
        final SpaceMedia? m = snap.data;
        if (m == null) {
          if (snap.connectionState == ConnectionState.done) {
            return _Typographic(date: date, title: 'No picture this night', sub: 'APOD skipped this day.');
          }
          return ColoredBox(color: field);
        }
        final String? image = m.displayImageUrl;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onOpenPicture(m),
          onVerticalDragEnd: (d) {
            final double v = d.primaryVelocity ?? 0;
            if (v < -250) onOpenCaption(m);
            if (v > 250) onSameNight();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: field),
              if (image != null)
                Image.network(
                  image,
                  fit: BoxFit.cover,
                  frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: sync ? Duration.zero : Motion.swap,
                    curve: Motion.easeOut,
                    child: child,
                  ),
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                )
              else
                _Typographic(date: date, title: m.title, sub: 'Tap to open this page', outline: true),
              if (m.type == 'video')
                Center(
                  child: Glass(
                    opacity: .25,
                    child: const SizedBox(
                      width: Sizes.playButton,
                      height: Sizes.playButton,
                      child: Icon(Icons.play_arrow_rounded, size: Sizes.play, color: Sky.ink),
                    ),
                  ),
                ),
              const _Scrim(),
              Positioned(
                left: Space.xl,
                right: Space.xl,
                bottom: 168,
                child: _Caption(media: m, isLatest: isLatest),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: .62,
          widthFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, .55, 1],
                colors: [Colors.transparent, Color(0xE605060A), Sky.void_],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.media, required this.isLatest});
  final SpaceMedia media;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    final Color accent = context.watch<DayFocus>().accent;
    final String kind = media.type == 'video' ? 'Video' : (media.type == 'other' ? 'Page' : '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(spacing: Space.s, children: [
          if (isLatest) Chip2(label: 'Tonight', dot: accent) else Chip2(label: '${media.date.year}'),
          if (kind.isNotEmpty) Chip2(label: kind),
        ]),
        const SizedBox(height: Space.s),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(dateMark(media.date), style: display(Display.day)),
        ),
        const SizedBox(height: Space.xs),
        Text(media.title, style: displayTitle(Display.title), maxLines: 3),
        const SizedBox(height: Space.xs),
        Text(
          'Swipe up to read · down for this night in every year',
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ],
    );
  }
}

/// A night with no picture to show: the date and title set on Deep.
class _Typographic extends StatelessWidget {
  const _Typographic({required this.date, required this.title, required this.sub, this.outline = false});
  final DateTime date;
  final String title;
  final String sub;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Sky.void_,
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(Space.xxl),
          padding: const EdgeInsets.all(Space.xl),
          decoration: BoxDecoration(
            color: Sky.deep,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: Sky.oIII.withValues(alpha: outline ? .7 : .25)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dateLong(date), style: display(Display.heading)),
              const SizedBox(height: Space.s),
              Text(title, style: displayTitle(Display.sheetTitle)),
              const SizedBox(height: Space.s),
              Text(sub, style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
        ),
      ),
    );
  }
}
