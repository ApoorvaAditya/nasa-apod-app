import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nasa_apod_app/models/day_row.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/utils/dates.dart';
import 'package:nasa_apod_app/sky/archive_views.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';

/// The whole archive as one picture: a row per year (newest at the top) and a cell
/// per day, coloured by that day's picture. Drag across it for a loupe, lift to open
/// that night.
class SpectrumView extends StatefulWidget {
  const SpectrumView({super.key, required this.archive, required this.accent, required this.onOpen});

  final Archive archive;
  final Color accent;
  final ValueChanged<DateTime> onOpen;

  @override
  State<SpectrumView> createState() => _SpectrumViewState();
}

enum _View { spectrum, years, search }

class _SpectrumViewState extends State<SpectrumView> {
  _View _view = _View.spectrum;
  DateTime? _hover;
  Offset _hoverAt = Offset.zero;

  Archive get a => widget.archive;

  @override
  void initState() {
    super.initState();
    a.loadYears().then((_) {
      if (mounted) a.fillColors(() => mounted);
    });
  }

  int get _rows => a.latest.year - a.first.year + 1;

  DateTime? _dateAt(Offset p, Size size) {
    if (p.dx < 0 || p.dy < 0 || p.dx >= size.width || p.dy >= size.height) return null;
    final int row = (p.dy / size.height * _rows).floor();
    final int col = (p.dx / size.width * 366).floor();
    final int year = a.latest.year - row;
    final DateTime d = DateTime(year, 1, 1 + col);
    if (d.year != year || d.isBefore(a.first) || d.isAfter(a.latest)) return null;
    return d;
  }

  void _move(Offset p, Size size) {
    final DateTime? d = _dateAt(p, size);
    if (d != _hover && d != null) HapticFeedback.selectionClick();
    setState(() {
      _hover = d;
      _hoverAt = p;
    });
  }

  void _lift() {
    final DateTime? d = _hover;
    setState(() => _hover = null);
    if (d != null && !a.missing.contains(d)) widget.onOpen(d);
  }

  DayRow? _row(DateTime d) {
    final List<DayRow>? rows = a.year(d.year);
    if (rows == null) return null;
    for (final DayRow r in rows) {
      if (r.date == d) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final int known = a.dayCount - a.missing.length;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.xl + 36, Space.l, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ARCHIVE', style: display(44)),
            const SizedBox(height: Space.xs),
            Text(
              '${_fmt(known)} nights since 1995. Drag across to look, lift to open.',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: Space.m),
            Wrap(
              spacing: Space.s,
              children: [
                for (final (_View v, String label) in const [
                  (_View.spectrum, 'Spectrum'),
                  (_View.years, 'Years'),
                  (_View.search, 'Search'),
                ])
                  Chip2(
                    label: label,
                    filled: _view == v ? widget.accent.withValues(alpha: .85) : null,
                    onTap: () => setState(() => _view = v),
                  ),
              ],
            ),
            const SizedBox(height: Space.m),
            if (_view == _View.years)
              Expanded(child: YearsView(archive: a, onOpen: widget.onOpen))
            else if (_view == _View.search)
              Expanded(child: SearchView(archive: a, onOpen: widget.onOpen))
            else
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final Size size = Size(box.maxWidth, (box.maxHeight - 110).clamp(120, _rows * 14.0));
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GestureDetector(
                            onPanDown: (d) => _move(d.localPosition, size),
                            onPanUpdate: (d) => _move(d.localPosition, size),
                            onPanEnd: (_) => _lift(),
                            onPanCancel: () => setState(() => _hover = null),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  size: size,
                                  painter: _SpectrumPainter(a, Listenable.merge([a, a.colorsListenable])),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Jan', style: TextStyle(fontSize: 11, color: Sky.dim)),
                              Text('Jun', style: TextStyle(fontSize: 11, color: Sky.dim)),
                              Text('Dec', style: TextStyle(fontSize: 11, color: Sky.dim)),
                            ],
                          ),
                          const SizedBox(height: Space.s),
                          Text(
                            'Colours fill in as pictures load. A dark cell is a day without its colour yet, '
                            'or a day APOD skipped.',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                      if (_hover != null) _loupe(_hover!, size),
                    ],
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _loupe(DateTime d, Size size) {
    const double r = 60;
    final DayRow? row = _row(d);
    final Color fill = a.colorOf(d) ?? Sky.panel;
    final double left = (_hoverAt.dx - r).clamp(-r / 2, size.width - r * 1.5);
    final double top = (_hoverAt.dy - r * 2.6).clamp(-r * 2, size.height);
    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        child: Container(
          width: r * 2,
          height: r * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 30, offset: Offset(0, 10))],
          ),
          child: ClipOval(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (row?.thumbnailUrl != null)
                  ExtendedImage.network(row!.thumbnailUrl!, fit: BoxFit.cover, cache: true),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xCC05060A)],
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, .72),
                  child: Text(
                    a.missing.contains(d) ? 'NO APOD' : dateShortYear(d),
                    style: display(18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _fmt(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

class _SpectrumPainter extends CustomPainter {
  _SpectrumPainter(this.a, Listenable repaint) : super(repaint: repaint);
  final Archive a;

  @override
  void paint(Canvas canvas, Size size) {
    final int rows = a.latest.year - a.first.year + 1;
    final double w = size.width / 366, h = size.height / rows;
    final Paint p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = Sky.deep);
    for (int row = 0; row < rows; row++) {
      final int year = a.latest.year - row;
      for (int col = 0; col < 366; col++) {
        final DateTime d = DateTime(year, 1, 1 + col);
        if (d.year != year || d.isBefore(a.first) || d.isAfter(a.latest) || a.missing.contains(d)) continue;
        p.color = a.colorOf(d) ?? Sky.panel;
        canvas.drawRect(Rect.fromLTWH(col * w, row * h, w + .5, h - (h > 6 ? 1 : 0)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_SpectrumPainter old) => false;
}
