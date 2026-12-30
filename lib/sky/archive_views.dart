import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/day_row.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils/dates.dart';

/// Every year as a row: its number, how many nights, and its colour strip.
/// Tapping a year opens a grid of its pictures.
class YearsView extends StatefulWidget {
  const YearsView({super.key, required this.archive, required this.onOpen});

  final Archive archive;
  final ValueChanged<DateTime> onOpen;

  @override
  State<YearsView> createState() => _YearsViewState();
}

class _YearsViewState extends State<YearsView> {
  int? _year;

  @override
  Widget build(BuildContext context) {
    final Archive a = widget.archive;
    if (_year != null) {
      return _YearGrid(
        archive: a,
        year: _year!,
        onBack: () => setState(() => _year = null),
        onOpen: widget.onOpen,
      );
    }
    final List<int> years = a.yearsNewestFirst.toList();
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: Space.listEnd),
      itemCount: years.length,
      separatorBuilder: (_, __) => const SizedBox(height: Space.s),
      itemBuilder: (_, i) {
        final int y = years[i];
        final int count = a.year(y)?.length ?? 0;
        return InkWell(
          borderRadius: BorderRadius.circular(Radii.button),
          onTap: () => setState(() => _year = y),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Row(
              children: [
                SizedBox(width: Sizes.yearColumn, child: Text('$y', style: displayTitle(Display.title))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.strip),
                    child: CustomPaint(
                      size: const Size(double.infinity, Sizes.yearStrip),
                      painter: _YearStrip(a, y, a.colorsListenable),
                    ),
                  ),
                ),
                const SizedBox(width: Space.m),
                SizedBox(
                  width: Sizes.countColumn,
                  child: Text(count == 0 ? '' : '$count',
                      textAlign: TextAlign.end, style: Theme.of(context).textTheme.labelMedium),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _YearStrip extends CustomPainter {
  _YearStrip(this.a, this.year, Listenable repaint) : super(repaint: repaint);
  final Archive a;
  final int year;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()..color = Sky.deep;
    canvas.drawRect(Offset.zero & size, p);
    final double w = size.width / 366;
    for (int col = 0; col < 366; col++) {
      final DateTime? d = a.dayInYear(year, col);
      if (d == null || a.missing.contains(d)) continue;
      p.color = a.colorOf(d) ?? Sky.panel;
      canvas.drawRect(Rect.fromLTWH(col * w, 0, w + .5, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_YearStrip old) => old.year != year;
}

class _YearGrid extends StatelessWidget {
  const _YearGrid({required this.archive, required this.year, required this.onBack, required this.onOpen});
  final Archive archive;
  final int year;
  final VoidCallback onBack;
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context) {
    final List<DayRow> rows = archive.year(year) ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Chip2(label: 'All years', icon: Icons.chevron_left, onTap: onBack),
            const SizedBox(width: Space.m),
            Text('$year', style: displayTitle(Display.title)),
            const Spacer(),
            Text('${rows.length} nights', style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
        const SizedBox(height: Space.m),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.only(bottom: Space.listEnd),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: Space.xs,
              crossAxisSpacing: Space.xs,
            ),
            itemCount: rows.length,
            itemBuilder: (_, i) =>
                _Thumb(row: rows[i], color: archive.colorOf(rows[i].date), onTap: () => onOpen(rows[i].date)),
          ),
        ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.row, required this.color, required this.onTap});
  final DayRow row;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.thumb),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: color ?? Sky.panel),
            if (row.thumbnailUrl != null) ExtendedImage.network(row.thumbnailUrl!, fit: BoxFit.cover, cache: true),
            Positioned(
              left: Space.xs,
              bottom: Space.xxs,
              child: Text(dateMark(row.date), style: displayTitle(Display.mark)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search every title in the archive.
class SearchView extends StatefulWidget {
  const SearchView({super.key, required this.archive, required this.onOpen});

  final Archive archive;
  final ValueChanged<DateTime> onOpen;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  String _q = '';

  List<DayRow> _results() {
    final String q = _q.trim().toLowerCase();
    if (q.length < 2) return const [];
    final Archive a = widget.archive;
    final List<DayRow> out = [];
    for (final DayRow r in a.rowsNewestFirst) {
      if (r.title.toLowerCase().contains(q)) {
        out.add(r);
        if (out.length >= 300) return out;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final List<DayRow> results = _results();
    final TextTheme t = Theme.of(context).textTheme;
    return Column(
      children: [
        TextField(
          autofocus: false,
          onChanged: (v) => setState(() => _q = v),
          textInputAction: TextInputAction.search,
          style: t.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Search titles, like Rosette or Saturn',
            hintStyle: t.bodyMedium?.copyWith(color: Sky.dim),
            prefixIcon: const Icon(Icons.search, color: Sky.dim),
            filled: true,
            fillColor: Sky.panel,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Radii.button),
              borderSide: const BorderSide(color: Sky.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Radii.button),
              borderSide: const BorderSide(color: Sky.line),
            ),
          ),
        ),
        const SizedBox(height: Space.m),
        Expanded(
          child: _q.trim().length < 2
              ? Center(child: Text('Type two letters or more.', style: t.labelMedium))
              : results.isEmpty
                  ? Center(child: Text('No titles match.', style: t.labelMedium))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: Space.listEnd),
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final DayRow r = results[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          onTap: () => widget.onOpen(r.date),
                          leading: SizedBox(
                            width: Sizes.searchThumb,
                            height: Sizes.searchThumb,
                            child: _Thumb(
                                row: r, color: widget.archive.colorOf(r.date), onTap: () => widget.onOpen(r.date)),
                          ),
                          title: Text(r.title, style: t.titleMedium, maxLines: 2),
                          subtitle: Text(dateLong(r.date), style: t.labelMedium),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
