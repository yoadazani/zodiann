// ZOD-ABT-001: the Android release guard in android/app/build.gradle.kts. A
// release assemble or bundle fails unless the `dart-defines` property carries
// a valid ZODIANN_BUILD_DATE (set by tool/build_release.dart). This is a source
// level tripwire in the style of device_test_build_test.dart; the real proof
// is the recorded Gradle runs (the --dry-run matrix and the real builds).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();

  test('the guard runs once the task graph is known, not at configuration', () {
    expect(gradle, contains('gradle.taskGraph.whenReady'));
  });

  test('it matches release assemble and bundle tasks only', () {
    expect(gradle, contains(r'^(assemble|bundle)(.*)Release$'));
    expect(gradle, isNot(contains('Profile')));
    expect(gradle, isNot(matches(RegExp(r'(assemble|bundle)\w*Debug'))));
  });

  test('it reads the dart-defines property and validates the date', () {
    expect(gradle, contains('"dart-defines"'));
    expect(gradle, contains('ZODIANN_BUILD_DATE'));
    expect(gradle, contains('LocalDate.parse'));
    expect(gradle, contains('java.util.Base64'));
  });

  test('its message names the wrapper', () {
    expect(gradle, contains('tool/build_release.dart'));
  });
}
