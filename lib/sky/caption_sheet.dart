import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/services/day_focus.dart';
import 'package:nasa_apod_app/services/saved_provider.dart';
import 'package:nasa_apod_app/services/settings_provider.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils.dart';
import 'package:nasa_apod_app/utils/dates.dart';
import 'package:nasa_apod_app/widgets/details_screen_widgets/wallpaper_button.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// Opens a day's explanation as a sheet over its picture, with three stops.
Future<void> showCaptionSheet(
  BuildContext context, {
  required SpaceMedia media,
  required VoidCallback onViewer,
  required ValueChanged<DateTime> onOpenDay,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: Colors.black.withValues(alpha: .4),
    builder: (sheetContext) => DraggableScrollableSheet(
      initialChildSize: .55,
      minChildSize: .18,
      maxChildSize: .95,
      snap: true,
      snapSizes: const [.18, .55, .95],
      expand: false,
      builder: (context, scroll) => _Sheet(
        media: media,
        scroll: scroll,
        onViewer: () {
          Navigator.of(sheetContext).pop();
          onViewer();
        },
        onOpenDay: (d) {
          Navigator.of(sheetContext).pop();
          onOpenDay(d);
        },
      ),
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.media, required this.scroll, required this.onViewer, required this.onOpenDay});

  final SpaceMedia media;
  final ScrollController scroll;
  final VoidCallback onViewer;
  final ValueChanged<DateTime> onOpenDay;

  Future<bool> _onLink(String url) async {
    final DateTime? d = apodDateFromUrl(url);
    if (d != null) {
      onOpenDay(d);
    } else {
      await Utils.launchURL(url);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = context.watch<DayFocus>().accent;
    final double fontSize = context.watch<SettingsProvider>().getFontSize();
    final TextTheme t = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: Sky.deep.withValues(alpha: .97),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .1))),
      ),
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(Space.l + 2, Space.s, Space.l + 2, Space.huge),
        children: [
          Center(
            child: Container(
              width: Sizes.handleWidth,
              height: Sizes.handleHeight,
              margin: const EdgeInsets.only(bottom: Space.m),
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(Radii.handle)),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(dateLong(media.date), style: display(Display.date))),
              Text(
                media.type == 'image' ? 'Image' : (media.type == 'video' ? 'Video' : 'Page'),
                style: t.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(media.title, style: displayTitle(Display.sheetTitle)),
          const SizedBox(height: Space.m),
          _ActionRow(media: media, accent: accent, onViewer: onViewer),
          const SizedBox(height: Space.m),
          HtmlWidget(
            media.description,
            textStyle: t.bodyLarge?.copyWith(fontSize: fontSize, color: const Color(0xFFD7DEEA)),
            customStylesBuilder: (e) => e.localName == 'a' ? {'color': '#3ee0d0', 'text-decoration': 'none'} : null,
            onTapUrl: _onLink,
          ),
          const SizedBox(height: Space.l),
          const Divider(height: Strokes.divider),
          const SizedBox(height: Space.m),
          Text(media.copyright != null ? 'Credit and copyright' : 'Credit', style: t.labelMedium),
          const SizedBox(height: Space.xs),
          if (media.credits != null)
            HtmlWidget(
              media.credits!,
              textStyle: t.bodyMedium?.copyWith(color: Sky.dim),
              customStylesBuilder: (e) => e.localName == 'a' ? {'color': '#9aa6bb'} : null,
              onTapUrl: _onLink,
            )
          else
            Text('Not listed on the page', style: t.bodyMedium?.copyWith(color: Sky.dim)),
          if (media.pageUrl != null) ...[
            const SizedBox(height: Space.m),
            GestureDetector(
              onTap: () => Utils.launchURL(media.pageUrl!),
              child: Text('Open on science.nasa.gov', style: t.bodyMedium?.copyWith(color: Sky.oIII)),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.media, required this.accent, required this.onViewer});

  final SpaceMedia media;
  final Color accent;
  final VoidCallback onViewer;

  @override
  Widget build(BuildContext context) {
    final SavedProvider saved = context.watch<SavedProvider>();
    final bool isSaved = saved.dates.contains(media.date);
    final bool image = media.type == 'image';
    return Row(
      children: [
        _Act(
          label: isSaved ? 'Saved' : 'Save',
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          on: isSaved,
          accent: accent,
          onTap: () => isSaved ? saved.removeSpaceMedia(spaceMedia: media) : saved.addSpaceMedia(media),
        ),
        _Act(
          label: 'Share',
          icon: Icons.ios_share,
          accent: accent,
          onTap: () => SharePlus.instance.share(ShareParams(uri: Uri.parse(media.shareUrl))),
        ),
        // iOS has no way for apps to set the wallpaper.
        if (image && defaultTargetPlatform == TargetPlatform.android)
          _Act(
            label: 'Wallpaper',
            icon: Icons.wallpaper,
            accent: accent,
            onTap: () {
              final WallpaperButton w = WallpaperButton(url: media.hdImageUrl ?? media.url, context: context);
              final DefaultWallpaperScreen screen = context.read<SettingsProvider>().getDefaultWallpaperScreen();
              if (screen == DefaultWallpaperScreen.alwaysAsk) {
                w.askUser(context);
              } else {
                w.setWallpaper(screen.index);
              }
            },
          ),
        _Act(
          label: image ? 'HD' : (media.type == 'video' ? 'Play' : 'Open'),
          icon: image ? Icons.zoom_out_map : Icons.open_in_new,
          accent: accent,
          onTap: onViewer,
        ),
      ],
    );
  }
}

class _Act extends StatelessWidget {
  const _Act({required this.label, required this.icon, required this.accent, required this.onTap, this.on = false});

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
        child: Material(
          color: on ? accent : Sky.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.button),
            side: BorderSide(color: on ? accent : Sky.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.button),
            onTap: onTap,
            child: SizedBox(
              height: Sizes.action,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: Sizes.iconMd, color: on ? Sky.void_ : Sky.ink),
                  const SizedBox(height: Space.xxs),
                  Text(
                    label,
                    style: TextStyle(fontSize: TextSize.label, fontWeight: FontWeight.w600, color: on ? Sky.void_ : Sky.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
