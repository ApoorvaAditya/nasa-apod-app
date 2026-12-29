import 'package:hive/hive.dart';

/// One Astronomy Picture of the Day.
///
/// Saved pictures are stored in Hive with the adapter below. Field numbers 0 to 6
/// match the adapter the app used before, so pictures saved by older versions
/// still load.
class SpaceMedia {
  final DateTime date;

  /// 'image', 'video' or 'other'.
  final String type;

  /// The picture shown in the app, the video's link, or the day's page for 'other'.
  final String url;
  final String? hdImageUrl;

  /// The explanation, as HTML with links.
  final String description;
  final String title;

  /// Credits, as HTML with links. `null` when the page names nobody.
  final String? credits;

  /// A still for lists: the picture itself or a video's thumbnail.
  final String? thumbnailUrl;

  /// This day's page on science.nasa.gov.
  final String? pageUrl;

  /// Who holds the copyright, when the page says so.
  final String? copyright;

  const SpaceMedia({
    required this.date,
    required this.type,
    required this.url,
    this.hdImageUrl,
    required this.description,
    required this.title,
    this.credits,
    this.thumbnailUrl,
    this.pageUrl,
    this.copyright,
  });

  /// The image to show for this day, if there is one.
  String? get displayImageUrl => thumbnailUrl ?? (type == 'image' ? url : null);

  /// The link to share: the day's page when we have it.
  String get shareUrl => pageUrl ?? url;

  /// Builds a SpaceMedia from one day's file in the feed (`v1/apod/YYYY-MM-DD.json`).
  factory SpaceMedia.fromFeedJson(Map<String, dynamic> json) {
    final String mediaType = json['media_type'] as String? ?? 'other';
    final String? pageUrl = json['page_url'] as String?;
    String? url = json['url'] as String?;
    if (mediaType == 'video' && url != null) {
      url = youtubeWatchUrl(url) ?? url;
    }
    return SpaceMedia(
      date: DateTime.parse(json['date'] as String),
      type: mediaType,
      url: url ?? pageUrl ?? json['apod_url'] as String,
      hdImageUrl: json['hdurl'] as String?,
      description: json['explanation_html'] as String? ?? json['explanation'] as String? ?? '',
      title: json['title'] as String,
      credits: json['credits_html'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String?,
      pageUrl: pageUrl,
      copyright: json['copyright'] as String?,
    );
  }

  /// `https://www.youtube.com/embed/ID?...` -> `https://www.youtube.com/watch?v=ID`
  static String? youtubeWatchUrl(String url) {
    final Match? m = RegExp(r'youtube(?:-nocookie)?\.com/embed/([\w-]+)').firstMatch(url);
    return m == null ? null : 'https://www.youtube.com/watch?v=${m.group(1)}';
  }

  @override
  bool operator ==(Object other) =>
      other is SpaceMedia && other.date == date && other.url == url && other.title == title;

  @override
  int get hashCode => Object.hash(date, url, title);
}

class SpaceMediaAdapter extends TypeAdapter<SpaceMedia> {
  @override
  final int typeId = 0;

  @override
  SpaceMedia read(BinaryReader reader) {
    final int numOfFields = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SpaceMedia(
      date: fields[0] as DateTime,
      type: fields[1] as String,
      url: fields[2] as String,
      hdImageUrl: fields[3] as String?,
      description: fields[4] as String,
      title: fields[5] as String,
      credits: fields[6] as String?,
      thumbnailUrl: fields[7] as String?,
      pageUrl: fields[8] as String?,
      copyright: fields[9] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, SpaceMedia obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.type)
      ..writeByte(2)
      ..write(obj.url)
      ..writeByte(3)
      ..write(obj.hdImageUrl)
      ..writeByte(4)
      ..write(obj.description)
      ..writeByte(5)
      ..write(obj.title)
      ..writeByte(6)
      ..write(obj.credits)
      ..writeByte(7)
      ..write(obj.thumbnailUrl)
      ..writeByte(8)
      ..write(obj.pageUrl)
      ..writeByte(9)
      ..write(obj.copyright);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) => other is SpaceMediaAdapter && other.typeId == typeId;
}
