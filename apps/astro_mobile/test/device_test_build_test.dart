import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // ZOD-NFR-002: performance is measured on a profile build, which must
  // install beside the app and never over it.
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();
  const guarded =
      r'\{(?:\s*//[^\n]*)*\s*if \(providers\.gradleProperty\("zodiannDeviceTest"\)\.isPresent\)'
      r' \{\s*applicationIdSuffix = "\.devicetest"';

  test('a debug device test build has its own id', () {
    expect(RegExp(r'\bdebug ' + guarded).hasMatch(gradle), isTrue);
  });

  // On the app's variant, not the build type: Flutter copies the app's profile
  // build type to every plugin library, and a library refuses a suffix.
  test('a profile device test build has its own id', () {
    expect(
      RegExp(
        r'onVariants\(selector\(\)\.withBuildType\("profile"\)\) \{ variant ->'
        r'\s*if \(providers\.gradleProperty\("zodiannDeviceTest"\)\.isPresent\)'
        r' \{\s*variant\.applicationId\.set\("com\.zodiann\.app\.devicetest"\)',
      ).hasMatch(gradle),
      isTrue,
    );
  });

  test('nothing else changes the application id', () {
    expect(gradle, contains('applicationId = "com.zodiann.app"'));
    expect('applicationIdSuffix'.allMatches(gradle), hasLength(1));
    expect('applicationId.set('.allMatches(gradle), hasLength(1));
  });
}
