import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nasa_apod_app/models/space_media.dart';

class CreditsDateFootnote extends StatelessWidget {
  const CreditsDateFootnote({
    super.key,
    required this.spaceMedia,
  });

  final SpaceMedia spaceMedia;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (spaceMedia.credits != null) ...[
          Icon(
            spaceMedia.copyright != null ? Icons.copyright : Icons.photo_camera,
            color: Colors.white54,
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: MediaQuery.of(context).size.width * 0.5,
            child: HtmlWidget(
              spaceMedia.credits!,
              textStyle: const TextStyle(
                color: Colors.white54,
              ),
              customStylesBuilder: (element) {
                switch (element.localName) {
                  case 'a':
                    return {'color': "rgba(255, 255, 255, 0.54)"};
                }
                return null;
              },
            ),
          ),
        ] else ...[
          const Text(
            'Public Domain',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white54,
            ),
          ),
        ],
        const Spacer(),
        Text(
          DateFormat.yMMMMd().format(spaceMedia.date),
          style: const TextStyle(
            color: Colors.white54,
          ),
        ),
      ],
    );
  }
}
