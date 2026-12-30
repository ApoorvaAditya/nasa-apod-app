/// One day in a year list: enough to draw a cell or a thumbnail.
class DayRow {
  final DateTime date;
  final String title;
  final String mediaType;
  final String? thumbnailUrl;

  const DayRow(this.date, this.title, this.mediaType, this.thumbnailUrl);

  factory DayRow.fromJson(Map<String, dynamic> j) => DayRow(
        DateTime.parse(j['date'] as String),
        j['title'] as String,
        j['media_type'] as String? ?? 'other',
        j['thumbnail_url'] as String?,
      );
}
