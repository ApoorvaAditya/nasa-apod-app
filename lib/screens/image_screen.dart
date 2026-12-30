import 'package:flutter/material.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/sky/glass.dart';
import 'package:nasa_apod_app/theme/tokens.dart';
import 'package:nasa_apod_app/widgets/details_screen_widgets/download_button.dart';
import 'package:photo_view/photo_view.dart';

/// The viewer: the HD picture when there is one, pinch to 8x, double tap to zoom.
class ImageScreen extends StatelessWidget {
  final SpaceMedia spaceMedia;
  final int index;

  const ImageScreen({super.key, required this.spaceMedia, required this.index});

  @override
  Widget build(BuildContext context) {
    final String url = spaceMedia.hdImageUrl ?? spaceMedia.url;
    return Scaffold(
      backgroundColor: Sky.void_,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PhotoView(
            backgroundDecoration: const BoxDecoration(color: Sky.void_),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.contained * 8,
            loadingBuilder: (_, __) => spaceMedia.displayImageUrl == null
                ? const SizedBox.shrink()
                : Image.network(spaceMedia.displayImageUrl!, fit: BoxFit.contain),
            imageProvider: NetworkImage(url),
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
            child: const Chip2(label: 'Pinch or double tap to zoom'),
          ),
        ],
      ),
    );
  }
}
