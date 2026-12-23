// ZOD-ABT-001: the compile-time define reaches the app. The key the app reads
// equals the release wrapper's, and a defined value arrives as `appBuildDate`.
//
// Run both ways (the verification task records both):
//   flutter test test/about/build_date_define_test.dart
//   flutter test --dart-define=ZODIANN_BUILD_DATE=2026-12-23 \
//     test/about/build_date_define_test.dart
import 'dart:io';

import 'package:astro_mobile/src/about/build_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/build_release.dart' show buildDateDefineName;

void main() {
  test('the app reads the key the wrapper sets', () {
    expect(buildDateDefineName, 'ZODIANN_BUILD_DATE');
    final source = File('lib/src/about/build_date.dart').readAsStringSync();
    expect(source, contains("String.fromEnvironment('$buildDateDefineName')"));
  });

  test('appBuildDate follows the define', () {
    const defined = bool.hasEnvironment('ZODIANN_BUILD_DATE');
    if (defined) {
      expect(appBuildDate, '2026.12.23');
    } else {
      expect(appBuildDate, isNull);
    }
  });
}
