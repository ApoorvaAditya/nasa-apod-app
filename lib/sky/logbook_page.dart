import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/screens/settings_screen.dart';
import 'package:nasa_apod_app/screens/submit_screen.dart';
import 'package:nasa_apod_app/services/saved_provider.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils/dates.dart';
import 'package:provider/provider.dart';

/// Saved nights, in the order they happened in the sky. Settings and the submit
/// form live behind the gear.
class LogbookPage extends StatelessWidget {
  const LogbookPage({super.key, required this.onOpen});

  final ValueChanged<DateTime> onOpen;

  void _menu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => Glass(
        radius: Radii.sheet,
        opacity: .95,
        padding: const EdgeInsets.symmetric(vertical: Space.l),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Settings'),
                onTap: () {
                  Navigator.of(sheet).pop();
                  Navigator.of(context).pushNamed(SettingsScreen.routeName);
                },
              ),
              ListTile(
                leading: const Icon(Icons.file_upload_outlined),
                title: const Text('Submit a picture to APOD'),
                onTap: () {
                  Navigator.of(sheet).pop();
                  Navigator.of(context).pushNamed(SubmitScreen.routeName);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<SpaceMedia> saved = [...context.watch<SavedProvider>().spaceMedias]
      ..sort((a, b) => b.date.compareTo(a.date));
    final TextTheme t = Theme.of(context).textTheme;
    final int? oldest = saved.isEmpty ? null : saved.last.date.year;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Space.l + 2, Space.l, Space.l + 2, Space.m),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('LOGBOOK', style: display(Display.heading))),
                      Chip2(label: 'More', icon: Icons.settings_outlined, onTap: () => _menu(context)),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    saved.isEmpty
                        ? 'Nights you save show up here.'
                        : '${saved.length} ${saved.length == 1 ? 'night' : 'nights'} saved · oldest $oldest',
                    style: t.labelMedium,
                  ),
                ],
              ),
            ),
          ),
          if (saved.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(Space.xxl),
                  child: Text(
                    'Open a night, swipe up and tap Save.',
                    textAlign: TextAlign.center,
                    style: t.bodyMedium?.copyWith(color: Sky.dim),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Space.s + 2, 0, Space.s + 2, Space.listEnd),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: Space.xs,
                  crossAxisSpacing: Space.xs,
                  childAspectRatio: 3 / 4,
                ),
                itemCount: saved.length,
                itemBuilder: (_, i) => _Cell(media: saved[i], onTap: () => onOpen(saved[i].date)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.media, required this.onTap});
  final SpaceMedia media;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String? image = media.displayImageUrl;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.thumb),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Sky.panel),
            if (image != null) ExtendedImage.network(image, fit: BoxFit.cover, cache: true),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC05060A)],
                ),
              ),
            ),
            Positioned(
              left: 6,
              bottom: 4,
              right: 6,
              child: Text(
                dateShortYear(media.date),
                style: displayTitle(Display.logbook),
              ),
            ),
            const Positioned(
              top: Space.gap,
              right: Space.gap,
              child: Icon(Icons.bookmark, size: Sizes.iconXs, color: Sky.sII),
            ),
          ],
        ),
      ),
    );
  }
}
