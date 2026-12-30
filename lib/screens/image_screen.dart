import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/widgets/details_screen_widgets/download_button.dart';
import 'package:photo_view/photo_view.dart';

/// The viewer: the HD picture when there is one, pinch to 8x, double tap to zoom,
/// and touch and hold for a loupe that follows your finger.
class ImageScreen extends StatefulWidget {
  final SpaceMedia spaceMedia;
  final int index;

  const ImageScreen({super.key, required this.spaceMedia, required this.index});

  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen> {
  static const double _size = 140;
  static const double _lift = 110; // the loupe sits above the finger so it isn't hidden
  Offset? _loupe;

  SpaceMedia get spaceMedia => widget.spaceMedia;

  @override
  Widget build(BuildContext context) {
    final String url = spaceMedia.hdImageUrl ?? spaceMedia.url;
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
            child: PhotoView(
              backgroundDecoration: const BoxDecoration(color: Sky.void_),
              minScale: PhotoViewComputedScale.contained,
              maxScale: PhotoViewComputedScale.contained * 8,
              loadingBuilder: (_, __) => spaceMedia.displayImageUrl == null
                  ? const SizedBox.shrink()
                  : Image.network(spaceMedia.displayImageUrl!, fit: BoxFit.contain),
              imageProvider: NetworkImage(url),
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
          Positioned(
            top: MediaQuery.of(context).padding.top + Space.s,
            right: Space.l,
            child: Row(
              children: [
                Glass(child: DownloadButton(url: url)),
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
            bottom: MediaQuery.of(context).padding.bottom + Space.xl,
            child: const Chip2(label: 'Pinch to zoom · hold for a loupe'),
          ),
        ],
      ),
    );
  }
}
