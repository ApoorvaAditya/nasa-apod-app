import 'package:flutter_test/flutter_test.dart';
import 'package:nasa_apod_app/utils/dates.dart';

void main() {
  test('reads APOD days out of links', () {
    expect(
      apodDateFromUrl('https://science.nasa.gov/image-article/apod-2025-october-4-the-rotating-moon/'),
      DateTime(2025, 10, 4),
    );
    expect(apodDateFromUrl('https://apod.nasa.gov/apod/ap970224.html'), DateTime(1997, 2, 24));
    expect(apodDateFromUrl('https://apod.nasa.gov/apod/ap230701.html'), DateTime(2023, 7, 1));
    expect(apodDateFromUrl('https://science.nasa.gov/mission/webb/'), isNull);
  });

  test('sets dates as month and day', () {
    expect(dateMark(DateTime(2026, 12, 9)), 'DEC 09');
  });

  test('sets dates with the year, in full or short', () {
    expect(dateLong(DateTime(2026, 12, 9)), 'DEC 09 2026');
    expect(dateShortYear(DateTime(2026, 12, 9)), "DEC 09 '26");
    expect(dateShortYear(DateTime(2005, 1, 31)), "JAN 31 '05");
  });

  test('keeps only the day', () {
    expect(dayOnly(DateTime(2026, 12, 9, 23, 59)), DateTime(2026, 12, 9));
  });
}
