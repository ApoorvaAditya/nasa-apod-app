import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/services/archive.dart';
import 'package:nasa_apod_app/sky/focus.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/utils.dart';
import 'package:nasa_apod_app/widgets/details_screen_widgets/download_button.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:provider/provider.dart';

/// The full-screen viewer, built on photo_view: pinch and pan up to 8x, double tap
/// to zoom in and out, swipe sideways to the night before or after, tap to hide
/// the controls, and touch and hold for a loupe that follows your finger. Shows the
/// HD file when the night has one.
class ImageScreen extends StatefulWidget {
  const ImageScreen({super.key, required this.spaceMedia, required this.index});

  /// The night it opens on, and its place in the archive (0 is the latest night).
  final SpaceMedia spaceMedia;
  final int index;

  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen> {
  static const double _size = 140;
  static const double _lift = 110; // the loupe sits above the finger so it isn't hidden
  late final PageController _pages = PageController(initialPage: widget.index);
  late int _index = widget.index;
  bool _chrome = true;
  bool _zoomed = false;
  Offset? _loupe;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Archive a = context.watch<Archive>();
    final SpaceMedia? current = _index == widget.index ? widget.spaceMedia : a.cached(a.dateAt(_index));
    final EdgeInsets pad = MediaQuery.of(context).padding;
    return Scaffold(
      backgroundColor: Sky.void_,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onLongPressStart: (d) => setState(() => _loupe = d.localPosition),
            onLongPressMoveUpdate: (d) => setState(() => _loupe = d.localPosition),
            onLongPressEnd: (_) => setState(() => _loupe = null),
            onLongPressCancel: () => setState(() => _loupe = null),
            child: PhotoViewGallery.builder(
              pageController: _pages,
              reverse: true, // newest on the right, as on the Sky page
              itemCount: a.dayCount,
              backgroundDecoration: const BoxDecoration(color: Sky.void_),
              scrollPhysics: _zoomed ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(),
              onPageChanged: (i) => setState(() => _index = i),
              scaleStateChangedCallback: (s) => setState(() => _zoomed = s != PhotoViewScaleState.initial),
              builder: (context, i) => PhotoViewGalleryPageOptions.customChild(
                childSize: MediaQuery.of(context).size,
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.contained * 8,
                initialScale: PhotoViewComputedScale.contained,
                onTapUp: (_, __, ___) => setState(() => _chrome = !_chrome),
                child: _Night(date: a.dateAt(i), first: i == widget.index ? widget.spaceMedia : null),
              ),
            ),
          ),
          if (_loupe != null)
            Positioned(
              left: _loupe!.dx - _size / 2,
              top: _loupe!.dy - _size / 2 - _lift,
              child: const IgnorePointer(
                child: RawMagnifier(
                  size: Size(_size, _size),
                  magnificationScale: 2.5,
                  focalPointOffset: Offset(0, _lift),
                  decoration: MagnifierDecoration(
                    shape: CircleBorder(side: BorderSide(color: Colors.white, width: 3)),
                    shadows: [BoxShadow(color: Color(0xAA000000), blurRadius: 30, offset: Offset(0, 10))],
                  ),
                ),
              ),
            ),
          // Controls fade out when you tap the picture, so it can stand alone.
          IgnorePointer(
            ignoring: !_chrome,
            child: AnimatedOpacity(
              opacity: _chrome ? 1 : 0,
              duration: Motion.tick * 2,
              child: Stack(
                children: [
                  Positioned(
                    top: pad.top + Space.s,
                    right: Space.l,
                    child: Row(
                      children: [
                        if (current?.type == 'image')
                          Glass(child: DownloadButton(url: current!.hdImageUrl ?? current.url)),
                        const SizedBox(width: Space.s),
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
                  Positioned(
                    left: Space.l,
                    right: Space.l,
                    bottom: pad.bottom + Space.l,
                    child: Glass(
                      radius: Radii.card,
                      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${dateMark(a.dateAt(_index))} ${a.dateAt(_index).year}',
                            style: display(28, height: 1),
                          ),
                          if (current != null)
                            Text(current.title, style: Theme.of(context).textTheme.titleMedium, maxLines: 2),
                          const SizedBox(height: Space.xs),
                          Text(
                            'Pinch or double tap to zoom · hold for a loupe · swipe for other nights',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One night in the viewer: its picture as large as the HD file allows, or a card
/// to play or open it when it isn't a picture.
class _Night extends StatelessWidget {
  const _Night({required this.date, this.first});
  final DateTime date;
  final SpaceMedia? first;

  @override
  Widget build(BuildContext context) {
    final Archive a = context.read<Archive>();
    return FutureBuilder<SpaceMedia?>(
      future: first != null ? Future.value(first) : a.day(date),
      initialData: first ?? a.cached(date),
      builder: (context, snap) {
        final SpaceMedia? m = snap.data;
        if (m == null) {
          return Center(
            child: snap.connectionState == ConnectionState.done
                ? Text('No picture this night', style: Theme.of(context).textTheme.labelMedium)
                : const CircularProgressIndicator(color: Sky.oIII),
          );
        }
        if (m.type != 'image') {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m.displayImageUrl != null) Flexible(child: Image.network(m.displayImageUrl!, fit: BoxFit.contain)),
                const SizedBox(height: Space.l),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Sky.panel, foregroundColor: Sky.ink),
                  onPressed: () => Utils.launchURL(m.url),
                  icon: Icon(m.type == 'video' ? Icons.play_arrow_rounded : Icons.open_in_new),
                  label: Text(m.type == 'video' ? 'Play the video' : 'Open this page'),
                ),
              ],
            ),
          );
        }
        final String? preview = m.displayImageUrl;
        return Image.network(
          m.hdImageUrl ?? m.url,
          fit: BoxFit.contain,
          // Show the smaller picture while the HD file downloads.
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (preview != null) Image.network(preview, fit: BoxFit.contain),
                Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: Sky.oIII,
                    backgroundColor: Colors.transparent,
                    value: progress.expectedTotalBytes == null
                        ? null
                        : progress.cumulativeBytesLoaded / progress.expectedTotalBytes!,
                  ),
                ),
              ],
            );
          },
          errorBuilder: (_, __, ___) =>
              preview == null ? const SizedBox.shrink() : Image.network(preview, fit: BoxFit.contain),
        );
      },
    );
  }
}
