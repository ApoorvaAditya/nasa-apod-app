import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:nasa_apod_app/widgets/centered_circular_progress_indicator.dart';

class SpaceDisplayImage extends StatelessWidget {
  /// The image to show, or `null` to show the placeholder.
  final String? url;
  final String type;

  const SpaceDisplayImage({
    super.key,
    required this.url,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    if (url == null) {
      return Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Image.asset('assets/images/placeholder.png', fit: BoxFit.contain),
          Icon(type == 'video' ? Icons.play_circle_filled : Icons.open_in_new, color: Colors.white, size: 50),
        ],
      );
    }
    return ExtendedImage.network(
      url!,
      fit: BoxFit.contain,
      loadStateChanged: (ExtendedImageState state) {
        switch (state.extendedImageLoadState) {
          case LoadState.loading:
            return const SizedBox(
              height: 300,
              width: double.infinity,
              child: CenteredCircularProgressIndicator(),
            );
          case LoadState.completed:
            return Stack(
              children: <Widget>[
                ExtendedRawImage(
                  image: state.extendedImageInfo?.image,
                ),
                if (type == 'video')
                  const Positioned.fill(
                    child: Icon(
                      Icons.play_circle_filled,
                      color: Colors.white,
                      size: 50,
                    ),
                  ),
              ],
            );
          case LoadState.failed:
            return GestureDetector(
              onTap: () {
                state.reLoadImage();
              },
              child: const SizedBox(
                height: 300,
                width: double.infinity,
                child: Center(
                  child: Icon(Icons.replay),
                ),
              ),
            );
          default:
            return null;
        }
      },
    );
  }
}
