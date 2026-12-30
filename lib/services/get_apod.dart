import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:nasa_apod_app/models/space_media.dart';

/// The static APOD feed this app reads, built daily by the GitHub Action in this
/// repository (see feed/ and .github/workflows/apod-feed.yml) and served by GitHub Pages.
const String feedBaseUrl = 'https://apoorvaaditya.github.io/nasa-apod-app/v1';

final http.Client _client = http.Client();

String _two(int n) => n.toString().padLeft(2, '0');

String feedDateKey(DateTime date) => '${date.year}-${_two(date.month)}-${_two(date.day)}';

Future<Map<String, dynamic>?> _getJson(String path) async {
  final http.Response response = await _client.get(Uri.parse('$feedBaseUrl/$path'));
  if (response.statusCode == 404) return null;
  if (response.statusCode >= 400) {
    throw http.ClientException('HTTP ${response.statusCode} for $path');
  }
  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

/// The picture for one day, or `null` if APOD skipped that day.
Future<SpaceMedia?> getAPOD({required DateTime date}) async {
  final Map<String, dynamic>? json = await _getJson('apod/${feedDateKey(date)}.json');
  return json == null ? null : SpaceMedia.fromFeedJson(json);
}

/// The newest picture's date, from the feed's index.
Future<DateTime?> getLatestDate() async {
  final Map<String, dynamic>? index = await _getJson('index.json');
  final String? latest = index?['latest_date'] as String?;
  return latest == null ? null : DateTime.parse(latest);
}

/// The feed's index.json.
Future<Map<String, dynamic>?> getIndex() => _getJson('index.json');

/// One year's small rows (date, title, media_type, thumbnail_url), newest first.
Future<List<Map<String, dynamic>>> getYear(int year) async {
  final http.Response response = await _client.get(Uri.parse('$feedBaseUrl/years/$year.json'));
  if (response.statusCode == 404) return const [];
  if (response.statusCode >= 400) {
    throw http.ClientException('HTTP ${response.statusCode} for years/$year.json');
  }
  return (jsonDecode(utf8.decode(response.bodyBytes)) as List).cast<Map<String, dynamic>>();
}
