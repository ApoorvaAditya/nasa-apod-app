import 'package:flutter_test/flutter_test.dart';
import 'package:nasa_apod_app/main.dart';

// Importing main.dart makes the test runner compile every screen of the app, so
// a package that no longer builds with the current Flutter fails here quickly.
void main() {
  test('the app compiles', () {
    expect(MyApp.new, isNotNull);
  });
}
