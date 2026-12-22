# ZOD-DAT-011 Verify no network, analytics or third-party data paths Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Prove, and keep proving, that Zodiann never sends data off the device: no analytics or crash-reporting package in `pubspec.lock`, no network code or permission in any plugin the app ships, a written per-package review of the whole runtime closure, a standing checklist (backed by a failing test) for every future dependency, and a recorded network-traffic capture of a full manual walkthrough.

**Architecture:** One reviewed ledger (`docs/privacy/dependency-audit.md`) is the record. A new architecture test (`test/architecture/dependency_audit_test.dart`, helpers in `dependency_audit.dart`, following the `dependency_closure.dart` pattern) enforces it on every `melos run test`: lock denylist, ledger completeness by name and version, and a static scan of every plugin's native sources and manifests. The release APK permission check and the device capture are one-off evidence recorded in PROGRESS. `no_network_test.dart` (ZOD-FND-007) stays unchanged.

**Tech Stack:** Dart (`package:test`, `dart pub deps --json`, `.dart_tool/package_config.json`), `aapt2`, `adb`.

**Task:** `docs/development/settings-persistence/ZOD-DAT-011-verify-no-network-analytics-third-party-data-paths-exist.md`. **Spec:** DATA-5, DATA-6, DATA-7, DATA-8, NFR-R3 (NFR-R3's pinning and runtime-script parts are ZOD-NFR-016's; see Scope).

## Scope

In:
- The ledger: every package in the app's runtime closure (`apps/astro_mobile`, runtime edges only) with version, source, native code present or not, network verdict and the basis for it. Includes `share_plus`, `file_picker` and their transitive packages (task note from ZOD-DAT-008).
- The analytics and crash-reporting denylist over **all** `pubspec.lock` entries, dev included (criterion 2 says "`pubspec.lock`"). No current entry matches it, so it is a tripwire, not a finding; the ledger says so.
- The static native audit of plugin Android, iOS and darwin sources and manifests, and of plugin Gradle dependencies.
- The release-APK permission check and the on-device traffic capture (criterion 1).
- The standing checklist and its enforcement.

Out:
- Exact version pinning and the "no external scripts at runtime" audit: ZOD-NFR-016 (it depends on this task). This plan only records what DAT-011 finds that NFR-016 must handle (the `sqlite3` build hook below).
- The About privacy copy: ZOD-ABT-006 consumes the verified facts; its text is not touched here.
- iOS runtime capture: needs a Mac (iOS track, PROGRESS). The iOS audit here is static only and is recorded as such.
- Any change to the app's runtime code. Findings that would need one are surfaced to the owner, not fixed silently.

## Decisions

Decisions:

- **O1. Untracked files.** `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart` stay untracked and are never staged.
- **O2. Capture method.** A side-by-side debug test build (`-PzodiannDeviceTest=true`, application id `com.zodiann.app.devicetest`) on the owner's physical phone, with per-UID network byte counters read over `adb` before and after the walkthrough. No VPN app, no root. The installed app and its data are not touched.

- **D1. Ledger is keyed by name and version.** The test fails when a runtime-closure package has no row at its locked version. A `pub upgrade` of an audited package therefore forces a re-read. The failure message prints a ready row stub. This is the "standing checklist item for any future dependency addition" made executable.
- **D2. Static scan is a tripwire, not proof.** It greps plugin native sources for network APIs and manifests for network permissions. Every hit must be an entry in an explicit allowlist (file, pattern, reason) in the test. The proof is the ledger's read of each hit, the release APK having no network permission (Android denies sockets to a UID without `INTERNET`), and the capture.
- **D3. Evidence that cannot live in a test** (the APK permission dump, the capture) is recorded in PROGRESS Verification with commands, results and the commit it covers, and summarised in the ledger's "Runtime evidence" section.
- **D4. Debug build for the capture.** A release build would keep `com.zodiann.app` and overwrite the installed app (device-testing rule). The debug build declares `INTERNET`, so the capture measures an app that is permitted to use the network. The release permission check covers enforcement. The app is started with `adb shell am start`, not `flutter run`, so no tooling traffic exists; loopback is not counted by per-UID counters.
- **D5. `sqlite3` build-time download.** `sqlite3` 3.9.1's build hook (`hook/build.dart`, `downloadIntoOutputDirectoryShared`) fetches a prebuilt SQLite binary **while building**. `docs/licensing/third-party-inventory.md` (the `sqlite3` entry) already records the host (the package's GitHub release), the SHA-256 check and the CI cache, and that the 2026-11-23 release APK had no `libsqlite3.so`. It is not app runtime traffic and sends no user data, so it does not fail criterion 1. The ledger cites that entry, re-confirms it in Task 2 (host, hash check, cache, and whether `libsqlite3.so` is in the APK now), and hands the supply-chain fact to ZOD-NFR-016.
- **D6. Platform scope.** `dart pub deps` lists packages for every platform. The ledger gives each package one of three bases: *scanned* (has Android, iOS or darwin code that ships), *pure Dart* (no native code), or *not built into Android or iOS* (`*_windows`, `*_linux`, `*_web`, `win32`, `dbus`, `xdg_directories`, `windows_file_picker`). The third basis is supported by the plugins the Android build actually registers (`GeneratedPluginRegistrant.java` or `.flutter-plugins-dependencies` after `flutter pub get`, recorded in Task 2). `windows/`, `linux/` and `web/` directories are scanned too, so a mistaken basis still surfaces.

## Open items

1. D5 is recorded and handed to ZOD-NFR-016, not resolved here.
2. The walkthrough (Task 5) needs the owner at the phone for about ten minutes.

## Execution mode

Sequential, native (`executing-plans`). No subagents: the tasks share the ledger and the test, and each depends on the one before. Tooling: pinned SDK called by path, one package at a time, architecture tests with `dart test test/architecture` (never `flutter test`), per PROGRESS Architecture Conventions.

## File map

- Create `test/architecture/dependency_audit.dart`: pure helpers (lock parser, denylist matcher, ledger parser, runtime-closure lister, native scanner).
- Create `test/architecture/dependency_audit_test.dart`: the checker tests (synthetic inputs) and the repository tests (real lock, ledger, plugin sources).
- Create `docs/privacy/dependency-audit.md`: the ledger, the checklist, the runtime evidence.
- Modify `docs/PROGRESS.md`, `docs/development/TASKS.md`, the task file (status), and `docs/PROGRESS.md` Architecture Conventions (one line pointing at the checklist).
- No change to `apps/`, `packages/`, member pubspecs or `no_network_test.dart`.

## Tasks

### Task 1: Checker helpers, test first

**Files:** create `test/architecture/dependency_audit.dart`, `test/architecture/dependency_audit_test.dart`.

- [ ] **Step 1: Write the failing checker tests** on synthetic inputs (strings and temp directories), in `group('checkers')`:
  - `parseLock`: reads `package: {version, source}` from a `pubspec.lock` string; `sdk` entries kept with source `sdk`.
  - `analyticsHits(names)`: flags `firebase_*`, `sentry*`, `crashlytics`, `bugsnag*`, `appsflyer*`, `amplitude*`, `mixpanel*`, `posthog*`, `segment*`, `datadog*`, `instabug*`, `appcenter*`, `app_center*`, `matomo*`, `countly*`, `adjust_sdk`, `google_mobile_ads`, `google_analytics*`, `facebook_*`, `flutter_branch_sdk`, `onesignal*`, `wiredash`. A clean list returns empty; every listed prefix is exercised.
  - `parseLedger`: reads rows of the form `| name | version | ... |` and returns a name-to-version map. A row missing a verdict cell is an error.
  - `missingLedgerRows(closure, ledger)`: reports a package absent, and one present at a different version, and prints a row stub.
  - `scanNative(dir)`: flags `HttpURLConnection`, `okhttp`, `java.net.Socket`, `java.net.URL(`, `URLSession`, `NSURLConnection`, `CFNetwork`, `openConnection` in `.kt .java .swift .m .mm .h .c .cc .cpp` files; flags `<uses-permission>` of `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `CHANGE_NETWORK_STATE` in manifests; flags Gradle dependencies matching `firebase`, `play-services`, `okhttp`, `crashlytics`; ignores `example/`, `test/`, `androidTest/` directories and comment-only lines; an allowlisted `(file, pattern)` pair is not reported, and an allowlist entry that no longer matches anything is reported as stale.
  - `scanDart(dir)`: flags, in a package's `lib/`, `HttpClient`, `Socket.connect`, `RawSocket`, `ServerSocket`, `WebSocket`, `XMLHttpRequest`, `dart:html`, `package:http`, `package:web` `fetch`; same ignore, comment, allowlist and stale-entry rules as `scanNative`.
  - `resolvePackageRoot(rootUri, configDir)`: resolves both a relative `rootUri` (`../packages/x`) and a `file:///C:/...` URI through `Uri` and `toFilePath()` (Windows drive letters).
- [ ] **Step 2: Run, confirm RED** (`.fvm/flutter_sdk/bin/dart test test/architecture/dependency_audit_test.dart`, from the repo root; expected failure: compile error, `Not found: 'dependency_audit.dart'`).
- [ ] **Step 3: Implement** the helpers in `dependency_audit.dart` to make the checker tests pass, nothing more.
- [ ] **Step 4: Run, confirm GREEN**; `dart analyze --fatal-infos` and `dart format` clean on the two files.
- [ ] **Step 5: Commit** `test(ZOD-DAT-011): dependency audit checkers`.

### Task 2: Run the scan against the repository and read every finding

**Files:** none committed yet (scratch results only).

- [ ] **Step 1:** Run `dart pub deps --json` and list the runtime closure of `apps/astro_mobile` with locked versions; resolve each package's root through `.dart_tool/package_config.json`.
- [ ] **Step 2:** Run `scanNative` over each closure package that has an `android/`, `ios/`, `darwin/` or `src/` directory (known so far: `share_plus`, `file_picker_darwin`, `android_file_picker`, `flutter_timezone`, `shared_preferences_android`, `shared_preferences_foundation`, `path_provider_*`, `jni`, `jni_flutter`, `objective_c`, plus any the real closure adds; the list comes from the command, not from this plan).
- [ ] **Step 2b:** Run `scanDart` over `lib/` of every closure package. Expect allowlist entries for SDK packages (`flutter` has `NetworkImage`) and possibly web plugins; the ledger records a verdict for each.
- [ ] **Step 2c:** Run `flutter pub get` if `.flutter-plugins-dependencies` is absent, and record the plugins the Android build registers (D6).
- [ ] **Step 3:** Read every hit in its source. Known so far: `android_file_picker` `FileUtils.kt` imports `java.net.URLConnection` (expected: MIME-type guessing from a file name; confirm no connection is opened). Record each hit's verdict and the line read.
- [ ] **Step 4:** Start from the existing `sqlite3` entry in `third-party-inventory.md` (D5) and confirm it against `hook/build.dart` and its downloader. Update D5 with any difference.
- [ ] **Step 5:** Compare the closure with `docs/licensing/third-party-inventory.md` (which already lists the closure for licences) to catch packages added since; the ledger is built from the live closure, not copied from that file.
- [ ] **Step 6:** If any hit is a real network use by a shipped package, **stop** and report it to the owner before continuing.

### Task 3: Write the ledger and wire the repository tests

**Files:** create `docs/privacy/dependency-audit.md`; modify `test/architecture/dependency_audit_test.dart`.

- [ ] **Step 1: Write the repository tests first** in `group('repository')`: (a) no lock entry matches `analyticsHits`; (b) the ledger has a row at the locked version for every runtime-closure package; (c) `scanNative` and `scanDart` over every closure package return nothing outside the allowlist, and no allowlist entry is stale (the repository tests call the same helpers with the real paths); (d) the ledger names every allowlisted file. Run: RED (reason: ledger file missing).
- [ ] **Step 2: Write the ledger.** Sections: purpose and spec lines; **Checklist for adding or upgrading a dependency** (read the package's README and sources for network use; read its native code and manifest; read its transitive packages; check `pubspec.lock` for analytics; add the ledger row; run `dart test test/architecture`); the table (name, version, source, native code, verdict, basis); **Findings** (the allowlisted hits with the lines read, D5); **Runtime evidence** (filled in Tasks 4 and 5); **Not covered** (iOS runtime capture; NFR-016 items; the Flutter engine and Dart VM binaries are trusted and covered only by the permission check and the capture; the denylist matched no lock entry, so it is a tripwire, and `http`/`web_socket` are guarded by `no_network_test.dart`). The `flutter`, `flutter_localizations`, `flutter_web_plugins` and `sky_engine` rows carry an explicit verdict and basis.
- [ ] **Step 3:** Make the allowlist in the test match the findings, each entry carrying its reason.
- [ ] **Step 4: Run, confirm GREEN.** The tripwires are proven by the Task 1 checker tests, which call the same helpers on synthetic inputs (a lock with `sentry`, a manifest with a fake permission); no scratch files are needed.
- [ ] **Step 5:** Full `dart test test/architecture` (as CI), lint gates. Commit `test(ZOD-DAT-011): dependency audit ledger and repository checks`.

### Task 4: Release APK permission evidence

- [ ] **Step 1:** Build the release APK (`flutter build apk --release` with the pinned SDK called by path). Confirm the build output name and that it is **not** installed anywhere.
- [ ] **Step 2:** `aapt2 dump permissions <apk>` (`/c/Users/user/AppData/Local/Android/Sdk/build-tools/36.0.0/aapt2.exe`, as in the ZOD-FND-007 plan). Expected: no `android.permission.INTERNET` or other network permission; androidx's `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` is acceptable. List every permission found; any other permission (for example from `file_picker`) is judged against DATA-7 and reported.
- [ ] **Step 3:** `aapt2 dump badging <apk>` to confirm the package is `com.zodiann.app` (a record of what was audited, not an install).
- [ ] **Step 3b: Shipped dependency graph.** From `apps/astro_mobile/android`, run `./gradlew.bat :app:dependencies --configuration releaseRuntimeClasspath` with the JDK the Flutter build uses (a build step, not an install) and list the Maven artifacts. List the APK's dex package prefixes and `lib/*/*.so` names (`unzip -l <apk>` for the `.so` names and the `classes*.dex` files; `build-tools/36.0.0/dexdump.exe -l plain` on each dex for the package prefixes). Confirm none of `com/google/firebase`, `com/google/android/gms`, `okhttp3`, `io/sentry`, and no unexpected `.so`. Re-check `libsqlite3.so` (D5).
- [ ] **Step 4:** Record commands, output summary and the commit in the ledger's Runtime evidence and PROGRESS. If the build is not possible on this machine, say so; do not claim the check.

### Task 5: On-device capture (owner at the phone)

- [ ] **Step 1: Get approval for the install.** The side-by-side install does not touch `com.zodiann.app`; confirm with the owner before running it anyway (device-testing rule).
- [ ] **Step 2:** `flutter build apk --debug -PzodiannDeviceTest=true`. `aapt2 dump badging` must show `com.zodiann.app.devicetest` **before** `adb install`. Use `-d <device id>`; the id never goes into a file, commit or PR.
- [ ] **Step 3:** Find the test app's UID and a counter source that works on this Android version (`dumpsys netstats` detail, or the per-UID files where present). Control: read the counter for a browser UID, load a page, confirm the counter moves, so a zero for Zodiann means something.
- [ ] **Step 4:** Read Zodiann's counters (rx and tx bytes, all interfaces) **before**; clear nothing. Wi-Fi and mobile data both on.
- [ ] **Step 5: Walkthrough** by the owner, launched with `adb shell am start`. It covers every shipped screen and action, taken from the router and the settings panels at implementation time (not from memory): the wheel and its crossings, the square and its modes, saved squares (save, rename, open, delete), settings (appearance, language, square defaults, Your data), backup export (share sheet) and import (file picker), delete all data, About and the side drawer. Two app restarts. Record the list actually walked. For export, choose a local-only target (Save to device, Files), never a cloud or messaging target. Other apps (the share sheet, the file picker) run under other UIDs and are not measured; the record states that.
- [ ] **Step 6:** Read the counters **after**. Pass: rx and tx unchanged (zero delta) for the whole walkthrough; a UID absent from the stats before and a zero after both count as zero. A non-zero delta is a finding: stop and investigate before any claim.
- [ ] **Step 7:** Record in the ledger and PROGRESS: Android version family, the walkthrough list, the before and after counters, the control result. No device id, serial or account name.

### Task 6: Standing rule, documents, review, verification, PR

- [ ] **Step 1:** Add one line to PROGRESS Architecture Conventions beside the existing no-network line: a new or upgraded dependency needs a ledger row (`docs/privacy/dependency-audit.md`) and `dependency_audit_test.dart` green.
- [ ] **Step 2:** Note for ZOD-ABT-006: the audit facts it may state (no network permission in the release build, no analytics, no crash reporting, local storage only), with the commit they cover. Note for ZOD-NFR-016: D5 and the ledger as its starting inventory.
- [ ] **Step 3: Independent whole-branch review** by a fresh reviewer (`requesting-code-review`); fix important findings test-first.
- [ ] **Step 4: Verify** (`verification-before-completion`): `dart test test/architecture` exit code and counts; `melos run lint`; analyze and format on the new files; acceptance criteria one by one against the recorded evidence. Run only what is not already run, one package at a time.
- [ ] **Step 5:** Task file status, `TASKS.md`, PROGRESS (Completed Tasks, Current Task, Next Recommended, Technical Decisions, Verification, Git State). Commit `docs(ZOD-DAT-011): record the audit and verification`, push, open the PR, record the PR link in a follow-up commit.

## Acceptance mapping

| Criterion | Proven by |
|---|---|
| 1. Zero outbound requests during a full manual walkthrough | Task 5 counters (zero delta, control moves) plus Task 4 (release APK has no network permission) |
| 2. No analytics or crash-reporting package in `pubspec.lock` | Task 3 repository test (a), over all 158 lock entries |
| Detail: review every dependency including transitive | Ledger completeness test (b) and the Task 2 reads |
| Detail: no analytics or crash SDK anywhere in the graph | Test (a), the Gradle text scan in (c), and Task 4 step 3b on the release APK (Maven artifacts, dex prefixes, `.so` names) |
| Detail: standing checklist for future additions | Ledger checklist, enforced by tests (b) and (c), plus the PROGRESS convention |

## Risks

- **Per-UID counters may be coarse or unavailable** on the phone's Android version. Mitigation: the control step; fall back to `dumpsys netstats` detail with a forced poll. If no counter is trustworthy, report it and ask the owner to choose another capture method rather than claiming the criterion.
- **Ledger churn:** D1 makes every runtime-package upgrade need a row edit. Accepted: that is the DATA-8 requirement.
- **The scan reads the pub cache**, which CI has after `pub get`; the test fails loudly if a package root is missing rather than skipping.
- **Static scan misses** reflection or obfuscated calls. Stated in D2; the capture and the permission check are the proof.
- **iOS** is audited statically only.

## Plan review

Independent review by the `plan-reviewer` agent, two rounds.

**Round 1: approve after corrections.** No Critical findings.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Dart sources of dependencies were not scanned | Applied: `scanDart` in Tasks 1 to 3 |
| I2 | Important | Platform scope of the closure undefined | Applied: D6 and Task 2 step 2c |
| I3 | Important | Shipped Gradle and dex graph checked only as text | Applied: Task 4 step 3b and an acceptance row |
| I4 | Important | Walkthrough could generate traffic under other UIDs | Applied: local-only export target, caveat, zero-delta wording |
| I5 | Important | D5 re-derived instead of starting from the inventory entry | Applied: D5 rewritten |
| M1 to M7 | Minor | Approval wording, aapt2, pinned dart path and RED reasons, package-root resolution, tripwire proof, engine and denylist wording | All applied |

**Round 2: approve.** No Critical or Important findings; every round 1 finding confirmed resolved. Two Minor tooling points, both applied: the dex and `.so` listing tools, and `gradlew.bat`.

**Open items:** none. Unverified by the reviewer: that `dumpsys netstats` gives usable per-UID counters on the phone (the plan's stated risk, with a control step and fallback).
