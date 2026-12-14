# ZOD-NFR-011: supported Android versions

Minimum: Android 7.0 (API 24)

## Why

- NFR-C1 supports "the version range supported by the Flutter version that will be chosen" and leaves the exact range to the start of development.
- The pinned Flutter is 3.50.0. Its default `minSdkVersion` is 24; its Gradle plugin warns below 24 and fails below 23.
- **D1:** the value is 24, the floor of the pinned Flutter and what the app already built with. A higher value such as 28 would narrow the range NFR-C1 gives.
- **D2:** `android/app/build.gradle.kts` states the literal `minSdk = 24`, not `flutter.minSdkVersion`, so a Flutter upgrade cannot move the range silently. Flutter's `MinSdkVersionMigration` rewrites only values 16 to 23.

## Range

- No maximum is declared.
- `compileSdk` and `targetSdk` (36 with Flutter 3.50.0) are inherited from Flutter.

## Native code

The build hooks compile `libswisseph` and `libastronomy` for the app's `minSdk`, which the Flutter tool passes to them (`FlutterPlugin.kt`, `BaseFlutterTaskHelper.kt` `-dMinSdkVersion`, `native_assets.dart`).

## Verification

Verified on 2026-12-14 at commit `c857999`, on a debug APK (the release build was not checked):

- `flutter build apk --debug` exit 0, with no minimum-SDK warning or manifest merger error.
- `aapt2 dump badging`: `minSdkVersion` 24, `targetSdkVersion` 36, `compileSdkVersion` 36.
- `llvm-readelf -x .note.android.ident` on every library in the three ABIs (arm64-v8a, armeabi-v7a, x86_64): `libswisseph.so`, `libastronomy.so`, `libsqlite3.so` and the arm64 `libVkLayer_khronos_validation.so` are 24; `libdartjni.so` and `libdatastore_shared_counter.so` are 21; `libflutter.so` is 21 on armeabi-v7a and 24 elsewhere. None is above 24.

The library check is a one-off: the build does not enforce it for a prebuilt library. Repeat it when a native dependency or plugin is added.

**Not verified:** API 24 to 32 are supported by declaration only. The records show the app with its native libraries running on Android 13 (API 33) and newer. Only an early build without them ran on API 28, on an x86 emulator (ZOD-FND-005).

## Upgrading Flutter

`apps/astro_mobile/test/platform_versions_test.dart` fails if the new Flutter floor is higher than 24. Change the Gradle value, this record, the `pubspec.yaml` comment and that test together.

## iOS

The minimum iOS version is ZOD-IOS-008.
