import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:nasa_apod_app/services/settings_provider.dart';
import 'package:provider/provider.dart';

class DownloadButton extends StatelessWidget {
  static const String albumName = 'Astronomy Pictures';

  final GlobalKey<ScaffoldState>? scaffoldKey;
  final String url;
  const DownloadButton({super.key, this.scaffoldKey, required this.url});

  Future<void> _saveImage(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Downloading Image...'),
        // not-a-token: shown until the download replaces it.
        duration: const Duration(days: 365),
        backgroundColor: Colors.black,
        action: SnackBarAction(
          label: 'Hide',
          onPressed: () => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
        ),
      ),
    );

    final SettingsProvider settings = Provider.of<SettingsProvider>(context, listen: false);
    http.Response response;
    bool errorEncountered = false;
    final String albumName = settings.getAlbumName();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      if (!await Gal.hasPermission(toAlbum: true)) {
        await Gal.requestPermission(toAlbum: true);
      }
      response = await http.get(Uri.parse(url));
      await Gal.putImageBytes(response.bodyBytes, album: albumName);
    } catch (_) {
      errorEncountered = true;
    }

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: !errorEncountered
            ? Text('Saved Image to $albumName')
            : const Text('Failed to save image.'),
        backgroundColor: Colors.black,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.file_download),
      onPressed: () {
        _saveImage(context);
      },
    );
  }
}
