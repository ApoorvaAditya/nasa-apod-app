import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nasa_apod_app/sky/focus.dart';
import 'package:nasa_apod_app/sky/time_dial.dart';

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

  testWidgets('dragging the time dial reports the day it settles on', (tester) async {
    DateTime? settled;
    final List<DateTime> passed = [];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: TimeDial(
            first: DateTime(1995, 6, 16),
            last: DateTime(2026, 12, 29),
            initial: DateTime(2026, 12, 29),
            accent: Colors.red,
            onDay: passed.add,
            onSettle: (d) => settled = d,
          ),
        ),
      ),
    ));
    // Each day is 6 pixels wide: drag right by 60 to go back about 10 days.
    await tester.drag(find.byType(ListView), const Offset(60, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 200));
    expect(passed, isNotEmpty);
    expect(settled, isNotNull);
    expect(settled!.isBefore(DateTime(2026, 12, 29)), isTrue);
    expect(DateTime(2026, 12, 29).difference(settled!).inDays, inInclusiveRange(5, 20));
  });
}
