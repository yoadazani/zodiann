import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  final gradle = _read('android/app/build.gradle.kts');
  // Null, not a throw, so each test fails on its own.
  final gradleMin = int.tryParse(
    RegExp(
          r'^\s*minSdk\s*=\s*(\d+)\s*$',
          multiLine: true,
        ).firstMatch(gradle)?.group(1) ??
        '',
  );

  // ZOD-NFR-011: the minimum Android version is stated once in the build file,
  // matches the decision record, and is not below the pinned Flutter's floor.
  test('the build file pins one literal minSdk of 24', () {
    expect(
      RegExp(r'^\s*minSdk(Version)?\b', multiLine: true).allMatches(gradle),
      hasLength(1),
    );
    expect(gradleMin, 24);
  });

  test('the decision record states the same minimum', () {
    final recorded =
        RegExp(
          r'^Minimum: Android 7\.0 \(API (\d+)\)',
          multiLine: true,
        ).firstMatch(
          _read(
            '../../docs/decisions/ZOD-NFR-011-supported-android-versions.md',
          ),
        );
    expect(recorded, isNotNull);
    expect(int.parse(recorded!.group(1)!), gradleMin);
  });

  test('pubspec.yaml points at the decision record', () {
    expect(
      _read('pubspec.yaml'),
      contains('docs/decisions/ZOD-NFR-011-supported-android-versions.md'),
    );
    expect(_read('pubspec.yaml'), contains('API $gradleMin'));
  });

  test('the minimum is not below the pinned Flutter floor', () {
    final root = Platform.environment['FLUTTER_ROOT'];
    expect(root, isNotNull, reason: 'flutter test sets FLUTTER_ROOT');
    final floor = RegExp(r'val minSdkVersion: Int = (\d+)').firstMatch(
      _read(
        '$root/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt',
      ),
    );
    expect(floor, isNotNull);
    expect(gradleMin, greaterThanOrEqualTo(int.parse(floor!.group(1)!)));
  });

  test('no manifest overrides the minimum', () {
    for (final variant in ['main', 'debug', 'profile']) {
      final file = File('android/app/src/$variant/AndroidManifest.xml');
      if (!file.existsSync()) continue;
      expect(
        file.readAsStringSync(),
        isNot(contains('<uses-sdk')),
        reason: variant,
      );
      expect(
        file.readAsStringSync(),
        isNot(contains('overrideLibrary')),
        reason: variant,
      );
    }
  });
}
