# ZOD-NFR-011 Minimum Android Version Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Declare API 24 (Android 7.0) as the minimum Android version, document it, and reference it from the app's Gradle build file and `pubspec.yaml`.

**Architecture:** Replace the inherited `minSdk = flutter.minSdkVersion` with the literal `24`, so a Flutter upgrade cannot move the supported range silently. A decision record states the range; one host test keeps the Gradle file, the record, the pubspec reference and the pinned Flutter floor in agreement; one Android build proves the APK and its native libraries accept API 24.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned), Android Gradle (Kotlin DSL), NDK 28.2.13676358, `flutter_test`.

**Spec:** `assets/zodiann-specification.md` (NFR-C1); task file `docs/development/performance-accessibility-reliability/ZOD-NFR-011-define-and-document-the-supported-ios-android-version-range.md`.

## Global Constraints

- NFR-C1: "iOS and Android are supported, in the version range supported by the Flutter version that will be chosen. The exact range will be set at the start of development."
- Acceptance criterion: "A documented minimum Android version exists and is referenced by `pubspec.yaml`/platform manifests."
- Android and shared scope only. The iOS minimum is ZOD-IOS-008; do not touch `ios/`.
- Minimum: **API 24, Android 7.0** (`FlutterExtension.minSdkVersion` in the pinned SDK).
- No maximum is declared. `compileSdk` and `targetSdk` stay inherited from Flutter (36 in 3.50.0).
- No new dependency. The specification is not edited.
- Run SDK commands by path (`$HOME/fvm/versions/3.50.0/bin`), one at a time; `fvm` swallows exit codes.
- Public repository: no device identifiers or personal paths in committed files.
- Nothing is installed on any device.

## Decisions

- **D1, the value is 24.** It is the floor of the pinned Flutter (it warns below 24 and fails below 23) and what the app builds with today. The alternative, 28 (the oldest version the app has been run on), narrows the range NFR-C1 gives.
- **D2, pin the literal.** `minSdk = 24`, not `flutter.minSdkVersion`. Flutter's `MinSdkVersionMigration` rewrites only values 16 to 23, so the literal survives a build.
- **D3, the record lives in `docs/decisions/`**, beside the other tool and platform decisions.

## Review Focus

- A Flutter upgrade raises its floor above 24: the host test fails and names both numbers (Task 1).
- A plugin or native library needs more than API 24: the Android build or the ELF note check fails (Task 2).
- A manifest overrides the floor with `<uses-sdk>` or `tools:overrideLibrary`: the host test fails (Task 1).
- The record and the Gradle file drift apart: the host test fails (Task 1).
- A device on Android 7 or 8: **no test covers this.** The app has not been run below API 28, and testing is on a physical phone only. The record says so plainly (Task 1).

---

### Task 1: Pin, document and guard the minimum version

**Files:**
- Test (create): `apps/astro_mobile/test/platform_versions_test.dart`
- Create: `docs/decisions/ZOD-NFR-011-supported-android-versions.md`
- Modify: `apps/astro_mobile/android/app/build.gradle.kts` (the `minSdk` line and its comment)
- Modify: `apps/astro_mobile/pubspec.yaml` (comment under `environment:`)

**Interfaces:**
- Produces: the record line `Minimum: Android 7.0 (API 24)`, read by the test.

- [ ] **Step 1: Write the failing test**

Follow `test/platform_links_test.dart`: paths relative to the package root, `dart:io` reads. `gradleMin` is the integer captured by `^\s*minSdk\s*=\s*(\d+)\s*$` (multiline) in `android/app/build.gradle.kts`.

```dart
// ZOD-NFR-011: the minimum Android version is stated once in the build file,
// matches the decision record, and is not below the pinned Flutter's floor.
test('the build file pins one literal minSdk of 24', () {
  expect(RegExp(r'^\s*minSdk\b', multiLine: true).allMatches(gradle), hasLength(1));
  expect(gradleMin, 24);
});

test('the decision record states the same minimum', () {
  final recorded = RegExp(r'^Minimum: Android 7\.0 \(API (\d+)\)', multiLine: true)
      .firstMatch(_read('../../docs/decisions/ZOD-NFR-011-supported-android-versions.md'));
  expect(recorded, isNotNull);
  expect(int.parse(recorded!.group(1)!), gradleMin);
});

test('pubspec.yaml points at the decision record', () {
  expect(_read('pubspec.yaml'),
      contains('docs/decisions/ZOD-NFR-011-supported-android-versions.md'));
});

test('the minimum is not below the pinned Flutter floor', () {
  final root = Platform.environment['FLUTTER_ROOT'];
  expect(root, isNotNull, reason: 'flutter test sets FLUTTER_ROOT');
  final floor = RegExp(r'val minSdkVersion: Int = (\d+)').firstMatch(_read(
      '$root/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt'));
  expect(floor, isNotNull);
  expect(gradleMin, greaterThanOrEqualTo(int.parse(floor!.group(1)!)));
});

test('no manifest overrides the minimum', () {
  for (final variant in ['main', 'debug', 'profile']) {
    final file = File('android/app/src/$variant/AndroidManifest.xml');
    if (!file.existsSync()) continue;
    expect(file.readAsStringSync(), isNot(contains('<uses-sdk')), reason: variant);
    expect(file.readAsStringSync(), isNot(contains('overrideLibrary')), reason: variant);
  }
});
```

- [ ] **Step 2: Run it and confirm it fails**

Run, from `apps/astro_mobile`: `$HOME/fvm/versions/3.50.0/bin/flutter test test/platform_versions_test.dart`
Expected: non-zero exit. The literal test, the record test and the pubspec test fail; the manifest test passes.

- [ ] **Step 3: Implement**

`build.gradle.kts`: replace `minSdk = flutter.minSdkVersion` with `minSdk = 24`, with the comment `// ZOD-NFR-011: Android 7.0, see docs/decisions/ZOD-NFR-011-supported-android-versions.md`.

`pubspec.yaml`: add under `environment:` the comment `# ZOD-NFR-011: the minimum Android version (API 24) is set in android/app/build.gradle.kts; see docs/decisions/ZOD-NFR-011-supported-android-versions.md.`

The record has these sections and facts:
- The line `Minimum: Android 7.0 (API 24)`.
- Why: NFR-C1; the pinned Flutter 3.50.0 floor; D1 and D2.
- Range: no maximum; `compileSdk` and `targetSdk` 36 come from Flutter.
- Native code: the build hooks compile for the app's `minSdk` (ZOD-FND-003), checked in Task 2.
- Verified: what Task 2 checks. **Not verified:** running on API 24 to 27. The oldest version the app has run on is API 28 (ZOD-FND-005).
- When Flutter is upgraded: the host test fails if the new floor is higher; change the value and this record together.
- iOS: ZOD-IOS-008.

- [ ] **Step 4: Run the test and confirm it passes**

Same command. Expected: exit 0, 5 passed.

- [ ] **Step 5: Commit**

```bash
git add apps/astro_mobile/test/platform_versions_test.dart apps/astro_mobile/android/app/build.gradle.kts apps/astro_mobile/pubspec.yaml docs/decisions/ZOD-NFR-011-supported-android-versions.md
git commit -m "build(ZOD-NFR-011): pin Android 7.0 (API 24) as the minimum version"
```

### Task 2: Prove the build accepts API 24

**Files:** none committed; results go into the record and `docs/PROGRESS.md`.

- [ ] **Step 1: Build**

Run, from `apps/astro_mobile`: `$HOME/fvm/versions/3.50.0/bin/flutter build apk --debug`
Expected: exit 0, with no "minSdkVersion" warning or manifest merger error.

- [ ] **Step 2: Check what the APK declares**

Run: `<Android SDK>/build-tools/36.0.0/aapt2 dump badging build/app/outputs/flutter-apk/app-debug.apk`
Expected: the minimum SDK line reads `'24'`.

- [ ] **Step 3: Check every native library**

Unzip `lib/` from the APK into the session scratchpad, then run `<Android SDK>/ndk/28.2.13676358/toolchains/llvm/prebuilt/windows-x86_64/bin/llvm-readelf -n` on each `.so`.
Expected: in the `.note.android.ident` note, the first four bytes (little endian) are the API level. It is 24 (`18 00 00 00`) for `libswisseph.so` and `libastronomy.so`, and 24 or less for every other library that has the note. List any library without the note in the record.

- [ ] **Step 4: Run the gates**

From the repository root, one at a time, each expected exit 0: `$HOME/fvm/versions/3.50.0/bin/dart run melos run lint`; `$HOME/fvm/versions/3.50.0/bin/dart test test/architecture`; from `apps/astro_mobile`, `$HOME/fvm/versions/3.50.0/bin/flutter test`.

- [ ] **Step 5: Record the results**

Fill the record's Verified section with the APK value and the per-library levels. Then tick the criterion, set the task Done in the task file and `TASKS.md`, update `PROGRESS.md`, and commit as `docs(ZOD-NFR-011): record completion`.
