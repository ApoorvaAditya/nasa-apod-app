import 'package:flutter_test/flutter_test.dart';
import 'package:nasa_apod_app/models/space_media.dart';
import 'package:nasa_apod_app/services/get_apod.dart';

void main() {
  test('reads an image day from the feed', () {
    final SpaceMedia m = SpaceMedia.fromFeedJson(<String, dynamic>{
      'date': '2026-12-28',
      'title': 'Moon Corona, Halo, and Arcs over Manitoba',
      'media_type': 'image',
      'url':
          'https://assets.science.nasa.gov/dynamicimage/assets/science/cds/apod/apod/2026/december/MoonHalo.jpg?w=1280',
      'hdurl': 'https://assets.science.nasa.gov/content/dam/science/cds/apod/apod/2026/december/MoonHalo.jpg',
      'thumbnail_url':
          'https://assets.science.nasa.gov/dynamicimage/assets/science/cds/apod/apod/2026/december/MoonHalo.jpg?w=1280',
      'explanation': 'A ring around the Moon.',
      'explanation_html': 'A ring around the <a href="https://example.com">Moon</a>.',
      'credits': 'Matt McKean',
      'credits_html': '<a href="https://example.com/mckean">Matt McKean</a>',
      'copyright': 'Matt McKean',
      'page_url':
          'https://science.nasa.gov/image-article/apod-2026-december-28-moon-corona-halo-and-arcs-over-manitoba/',
      'apod_url': 'https://apod.nasa.gov/apod/ap261228.html',
    });
    expect(m.date, DateTime(2026, 12, 28));
    expect(m.type, 'image');
    expect(m.hdImageUrl, endsWith('MoonHalo.jpg'));
    expect(m.description, contains('<a href'));
    expect(m.displayImageUrl, m.thumbnailUrl);
    expect(m.shareUrl, startsWith('https://science.nasa.gov/'));
  });

  test('turns a YouTube embed into a watch link', () {
    final SpaceMedia m = SpaceMedia.fromFeedJson(<String, dynamic>{
      'date': '2026-12-22',
      'title': 'Stars Dance and Sing with Gaia',
      'media_type': 'video',
      'url': 'https://www.youtube.com/embed/_3pqiS2mtrI?feature=oembed',
      'thumbnail_url': 'https://img.youtube.com/vi/_3pqiS2mtrI/hqdefault.jpg',
      'explanation_html': 'Hear the stars.',
      'page_url': 'https://science.nasa.gov/image-article/apod-2026-december-22/',
      'apod_url': 'https://apod.nasa.gov/apod/ap261222.html',
    });
    expect(m.url, 'https://www.youtube.com/watch?v=_3pqiS2mtrI');
    expect(m.displayImageUrl, 'https://img.youtube.com/vi/_3pqiS2mtrI/hqdefault.jpg');
  });

  test('a page with no media falls back to its page link', () {
    final SpaceMedia m = SpaceMedia.fromFeedJson(<String, dynamic>{
      'date': '1996-01-01',
      'title': 'Interactive',
      'media_type': 'other',
      'url': null,
      'explanation_html': '',
      'page_url': 'https://science.nasa.gov/image-article/x/',
      'apod_url': 'https://apod.nasa.gov/apod/ap960101.html',
    });
    expect(m.url, 'https://science.nasa.gov/image-article/x/');
    expect(m.displayImageUrl, isNull);
  });

  test('builds day file names', () {
    expect(feedDateKey(DateTime(1995, 6, 16)), '1995-06-16');
  });
}
