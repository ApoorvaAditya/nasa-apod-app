import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/day_row.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/utils/dates.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:provider/provider.dart';

/// The same calendar night across every year since 1995, as a stack of prints you
/// flick through. Tapping one opens that year's night.
class NightStackScreen extends StatefulWidget {
  const NightStackScreen({super.key, required this.month, required this.day, required this.onOpen});

  final int month, day;
  final ValueChanged<DateTime> onOpen;

  @override
  State<NightStackScreen> createState() => _NightStackScreenState();
}

class _NightStackScreenState extends State<NightStackScreen> {
  final PageController _pages = PageController(viewportFraction: .72);
  double _page = 0;

  @override
  void initState() {
    super.initState();
    _pages.addListener(() => setState(() => _page = _pages.page ?? 0));
    context.read<Archive>().loadYears();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  List<DayRow> _nights(Archive a) {
    final List<DayRow> out = [];
    for (int y = a.latest.year; y >= a.first.year; y--) {
      for (final DayRow r in a.year(y) ?? const <DayRow>[]) {
        if (r.date.month == widget.month && r.date.day == widget.day) out.add(r);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final Archive a = context.watch<Archive>();
    final List<DayRow> nights = _nights(a);
    final DateTime label = DateTime(2000, widget.month, widget.day);
    return Scaffold(
      backgroundColor: Sky.void_,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.l, Space.s),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(dateMark(label), style: display(44)),
                        Text(
                          nights.isEmpty ? 'Finding this night in every year…' : '${nights.length} years of this night',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  Glass(
                    child: IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: nights.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: Sky.oIII))
                  : PageView.builder(
                      controller: _pages,
                      scrollDirection: Axis.vertical,
                      itemCount: nights.length,
                      itemBuilder: (_, i) {
                        final double d = (i - _page).clamp(-1.0, 3.0);
                        final double scale = d < 0 ? 1 + d * .08 : 1 - d * .1;
                        final double fade = d < 0 ? 1 + d : 1 - d * .25;
                        return Opacity(
                          opacity: fade.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: scale,
                            child: _Print(
                              row: nights[i],
                              color: a.colorOf(nights[i].date),
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.onOpen(nights[i].date);
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: Space.xl),
          ],
        ),
      ),
    );
  }
}

class _Print extends StatelessWidget {
  const _Print({required this.row, required this.color, required this.onTap});
  final DayRow row;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl + 4, vertical: Space.s),
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.card),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color ?? Sky.panel,
              border: Border.all(color: Colors.white.withValues(alpha: .13)),
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (row.thumbnailUrl != null) ExtendedImage.network(row.thumbnailUrl!, fit: BoxFit.cover, cache: true),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.center,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xE605060A)],
                    ),
                  ),
                ),
                Positioned(
                  left: Space.m,
                  right: Space.m,
                  bottom: Space.m,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${row.date.year}', style: display(40)),
                      Text(row.title, style: display(20, weight: FontWeight.w700, height: 1), maxLines: 2),
                    ],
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
