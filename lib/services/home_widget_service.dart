import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/sky/focus.dart';
import 'package:path_provider/path_provider.dart';

/// Puts tonight's picture on the Android home screen widget.
///
/// The widget's layout and drawing live in android/app/src/main (ApodWidgetProvider);
/// this writes what it shows: the date, the title and a small copy of the picture.
Future<void> updateHomeWidget(SpaceMedia media) async {
  if (!Platform.isAndroid) return;
  try {
    String? imagePath;
    final String? url = media.displayImageUrl;
    if (url != null) {
      final http.Response r = await http.get(Uri.parse(url));
      final img.Image? decoded = r.statusCode == 200 ? img.decodeImage(r.bodyBytes) : null;
      if (decoded != null) {
        // Widgets are drawn by the launcher, which limits how big a picture can be.
        final img.Image small = decoded.width > 720 ? img.copyResize(decoded, width: 720) : decoded;
        final Directory dir = await getApplicationSupportDirectory();
        final File file = File('${dir.path}/home_widget.jpg');
        await file.writeAsBytes(img.encodeJpg(small, quality: 85));
        imagePath = file.path;
      }
    }
    await HomeWidget.saveWidgetData<String>('apod_date', '${dateMark(media.date)} ${media.date.year}');
    await HomeWidget.saveWidgetData<String>('apod_title', media.title);
    await HomeWidget.saveWidgetData<String>('apod_image', imagePath, deleteFile: false);
    await HomeWidget.updateWidget(qualifiedAndroidName: 'com.apoorvaditya.nasa_apod_app.ApodWidgetProvider');
  } catch (_) {
    // The widget keeps what it showed last.
  }
}
