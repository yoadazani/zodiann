# ZOD-NFR-011: supported Android versions

Minimum: Android 7.0 (API 24)

## Why

- NFR-C1 supports "the version range supported by the Flutter version that will be chosen" and leaves the exact range to the start of development.
- The pinned Flutter is 3.50.0. Its default `minSdkVersion` is 24; its Gradle plugin warns below 24 and fails below 23.
- **D1:** the value is 24, the floor of the pinned Flutter and what the app already built with. 28, the oldest version the app has been run on, would narrow the range NFR-C1 gives.
- **D2:** `android/app/build.gradle.kts` states the literal `minSdk = 24`, not `flutter.minSdkVersion`, so a Flutter upgrade cannot move the range silently. Flutter's `MinSdkVersionMigration` rewrites only values 16 to 23.

## Range

- No maximum is declared.
- `compileSdk` and `targetSdk` (36 with Flutter 3.50.0) are inherited from Flutter.

## Native code

The build hooks compile `libswisseph` and `libastronomy` for the app's `minSdk`, which the Flutter tool passes to them (`FlutterPlugin.kt`, `BaseFlutterTaskHelper.kt` `-dMinSdkVersion`, `native_assets.dart`).

## Verification

Verified: pending (Task 2)

**Not verified:** running on API 24 to 27. The oldest version the app has run on is API 28, on an x86 emulator (ZOD-FND-005).

## Upgrading Flutter

`apps/astro_mobile/test/platform_versions_test.dart` fails if the new Flutter floor is higher than 24. Change the Gradle value, this record, the `pubspec.yaml` comment and that test together.

## iOS

The minimum iOS version is ZOD-IOS-008.
