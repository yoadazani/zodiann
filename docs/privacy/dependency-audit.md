# Dependency audit: no network, analytics or third-party data paths

Zodiann does not send data off the device. This is the record that shows it and the checklist that keeps it true.

- **DATA-5:** no personal information is collected and no data is sent off the device.
- **DATA-6:** all saved data is stored only on the device.
- **DATA-7:** the app works fully offline and requests no network permission.
- **DATA-8:** no analytics, crash reporting or other external service; every third-party dependency is checked before it is added.
- **NFR-R3:** no data goes to a third party; every library is pinned to a fixed version; nothing loads an external script or resource at runtime. The pinning and runtime-loading parts are in "Version pinning and runtime loading" below.

`test/architecture/dependency_audit_test.dart` enforces this file on every test run; `test/architecture/no_network_test.dart` (ZOD-FND-007) guards the manifests, the network package list and the app's own sources.

## Checklist: adding or upgrading a dependency

Do all of it before the dependency is merged.

1. Read the package's README and `lib/` for network use: HTTP, sockets, WebSocket, telemetry, update checks, remote config, font or asset downloads.
2. If it has native code (`android/`, `ios/`, `darwin/`, `src/`, `hook/`): read it and its `AndroidManifest.xml` and Gradle files for network APIs, permissions and Maven artifacts (Firebase, Play Services, OkHttp, crash reporting).
3. Do the same for every package it brings in (`dart pub deps --json`).
4. Check `pubspec.lock` for analytics, crash-reporting, advertising or attribution packages.
5. Add or change its row in the table below: the audited version, where it comes from, its native code, the verdict and the basis (what you read, not "looks fine").
6. If the scan reports a hit, read it. Add it to the allowlist in `dependency_audit_test.dart` with the reason, and to Findings below. If it is a real network use by a package the app ships, stop and ask the product owner.
7. Pin it: write the exact version into the `pubspec.yaml` that declares it (no `^`, no range), run `flutter pub get` with the pinned SDK, and commit the resulting `pubspec.lock`. Dev dependencies are pinned the same way.
8. Run `dart test test/architecture` (never `flutter test`) and keep it green.

## Runtime closure

The packages `apps/astro_mobile` reaches through its declared dependencies (`dart pub deps --json`, direct dependencies of each node), 10 workspace members excluded (their sources are covered by `no_network_test.dart`). Platform bases: the Android build registers `android_file_picker`, `flutter_timezone`, `jni`, `jni_flutter`, `path_provider_android`, `share_plus`, `shared_preferences_android` (and `integration_test`, a dev dependency); the iOS build registers `file_picker_darwin`, `flutter_timezone`, `path_provider_foundation`, `share_plus`, `shared_preferences_foundation` (and `integration_test`) (`apps/astro_mobile/.flutter-plugins-dependencies`, 2026-12-22). A package that is not in those lists and is a Windows, Linux or web implementation is "not built into Android or iOS".

Verdict "no network" means: no network use that sends data off the device in the shipped Android or iOS build, from the source read or scanned. The scans are tripwires (see Not covered); the proof is this table together with the release APK evidence and the traffic capture below.

| Package | Version | Source | Native code | Verdict | Basis |
|---|---|---|---|---|---|
| android_file_picker | 2.4.1 | hosted | android | no network | Android file picker. Source read: `URLConnection` is used only for `guessContentTypeFromStream` (offline MIME sniffing of bytes); no connection is opened (`FileUtils.kt` lines 31, 337) |
| args | 2.7.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| async | 2.13.1 | hosted | none | no network | `AsyncCache.fetch` is a memoising method, not a network call |
| boolean_selector | 2.1.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| characters | 1.4.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| clock | 1.1.3 | hosted | none | no network | Pure Dart; scanned, no network API |
| code_assets | 2.2.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| collection | 1.19.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| convert | 3.1.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| cross_file | 0.3.5+5 | hosted | none | no network | `XFile` type. `types/html.dart` is the web implementation (`XMLHttpRequest` for blob URLs), not built for Android or iOS |
| crypto | 3.0.8 | hosted | none | no network | Pure Dart; scanned, no network API |
| cupertino_ui | 1.1.6 | hosted | none | no network | Pure Dart; scanned, no network API |
| dbus | 0.8.1 | hosted | none | no network | Linux D-Bus client (`RawSocket` over a unix socket). Linux only; not built for Android or iOS |
| drift | 2.35.4 | hosted | web | no network | Local SQLite layer. `web/channel_legacy_dummy.dart` is a web stub; the web storage code is not built for Android or iOS |
| equatable | 3.0.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| fake_async | 1.3.3 | hosted | none | no network | Pure Dart; scanned, no network API |
| ffi | 2.2.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| ffi_leak_tracker | 0.1.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| file | 7.0.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| file_picker | 13.6.3 | hosted | none | no network | Picker front end; platform code is in `android_file_picker` and `file_picker_darwin`. The picker returns a local copy that the gateway clears afterwards (ZOD-DAT-008) |
| file_picker_darwin | 2.7.1 | hosted | darwin | no network | Scanned: no network API, no network permission, no analytics or network Gradle artifact in its native sources |
| file_picker_linux | 2.1.0 | hosted | none | no network | Not built into Android or iOS (Linux implementation); scanned, no network API |
| file_picker_platform_interface | 4.5.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| file_picker_web | 4.4.0 | hosted | none | no network | Not built into Android or iOS (web implementation); scanned, no network API |
| fixnum | 1.1.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| flutter | 0.0.0 | sdk | none | no network | Flutter SDK package: not scanned. App code is guarded by `no_network_test.dart`; the engine is trusted (Not covered) |
| flutter_localizations | 0.0.0 | sdk | none | no network | Flutter SDK package: not scanned. App code is guarded by `no_network_test.dart`; the engine is trusted (Not covered) |
| flutter_riverpod | 3.5.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| flutter_test | 0.0.0 | sdk | none | no network | Flutter SDK package: not scanned. App code is guarded by `no_network_test.dart`; the engine is trusted (Not covered) |
| flutter_timezone | 5.1.1 | hosted | android, ios | no network | Reads the device time zone name from the OS. Scan clean; the `example_agp8` manifests that declare `INTERNET` are the package’s demo app, not part of the plugin |
| flutter_web_plugins | 0.0.0 | sdk | none | no network | Flutter SDK package: not scanned. App code is guarded by `no_network_test.dart`; the engine is trusted (Not covered) |
| glob | 2.2.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| go_router | 18.1.4 | hosted | none | no network | Pure Dart; scanned, no network API |
| hooks | 2.2.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| intl | 0.20.3 | hosted | none | no network | Locale data and formatting. `http_request_data_reader.dart` and `web.dart` fetch locale data over http on the web only; the app bundles its locale data and imports neither |
| jni | 1.2.1 | hosted | android, linux, windows, src | no network | Scanned: no network API, no network permission, no analytics or network Gradle artifact in its native sources |
| jni_flutter | 1.1.0 | hosted | android | no network | JNI glue for Flutter. Scan clean; the `android_test_runner` manifests that declare `INTERNET` are the package’s test app, not part of the plugin |
| jni_util | 1.0.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| leak_tracker | 11.0.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| leak_tracker_flutter_testing | 3.0.10 | hosted | none | no network | Pure Dart; scanned, no network API |
| leak_tracker_testing | 3.0.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| listen | 1.0.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| logging | 1.3.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| matcher | 0.12.20 | hosted | none | no network | Pure Dart; scanned, no network API |
| material_color_utilities | 0.13.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| material_ui | 1.11.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| meta | 1.19.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| mime | 2.1.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| native_toolchain_c | 0.19.6 | hosted | none | no network | Pure Dart; scanned, no network API |
| objective_c | 9.6.4 | hosted | src, hook | no network | Scanned: no network API, no network permission, no analytics or network Gradle artifact in its native sources |
| package_config | 3.0.0 | hosted | none | no network | Build tooling in the declared graph. `util_io.dart` can open an `HttpClient` to read a package config over http; no Zodiann code imports `package:package_config/` |
| path | 1.9.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| path_provider | 2.1.6 | hosted | none | no network | Pure Dart; scanned, no network API |
| path_provider_android | 2.3.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| path_provider_foundation | 2.6.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| path_provider_linux | 2.2.2 | hosted | none | no network | Not built into Android or iOS (Linux implementation); scanned, no network API |
| path_provider_platform_interface | 2.1.3 | hosted | none | no network | Pure Dart; scanned, no network API |
| path_provider_windows | 2.3.0 | hosted | none | no network | Not built into Android or iOS (Windows implementation); scanned, no network API |
| petitparser | 7.1.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| platform | 3.1.6 | hosted | none | no network | Pure Dart; scanned, no network API |
| plugin_platform_interface | 2.1.8 | hosted | none | no network | Pure Dart; scanned, no network API |
| process | 5.0.6 | hosted | none | no network | Pure Dart; scanned, no network API |
| pub_semver | 2.2.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| record_use | 1.1.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| riverpod | 3.5.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| share_plus | 13.3.1 | hosted | android, ios | no network | Share sheet. Native code read for network APIs: none (scan clean); the Dart side hands a local file to the platform share sheet |
| share_plus_platform_interface | 7.2.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| shared_preferences | 2.5.6 | hosted | none | no network | Pure Dart; scanned, no network API |
| shared_preferences_android | 2.5.5 | hosted | android | no network | Scanned: no network API, no network permission, no analytics or network Gradle artifact in its native sources |
| shared_preferences_foundation | 2.6.2 | hosted | darwin | no network | Scanned: no network API, no network permission, no analytics or network Gradle artifact in its native sources |
| shared_preferences_linux | 2.4.1 | hosted | none | no network | Not built into Android or iOS (Linux implementation); scanned, no network API |
| shared_preferences_platform_interface | 2.4.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| shared_preferences_web | 2.4.3 | hosted | none | no network | Not built into Android or iOS (web implementation); scanned, no network API |
| shared_preferences_windows | 2.4.1 | hosted | none | no network | Not built into Android or iOS (Windows implementation); scanned, no network API |
| sky_engine | 0.0.0 | sdk | none | no network | Flutter SDK package: not scanned. App code is guarded by `no_network_test.dart`; the engine is trusted (Not covered) |
| source_span | 1.10.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| sqlite3 | 3.9.1 | hosted | hook (build time) | no network | SQLite binding. Runtime code is local file access. Its build hook downloads a prebuilt SQLite library at **build time** (D5, Findings); the hook code in `lib/src/hook/` mentions `HttpClient`. The web code (`wasm/`) is not built for Android or iOS |
| stack_trace | 1.12.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| state_notifier | 1.0.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| stream_channel | 2.1.4 | hosted | none | no network | Pure Dart; scanned, no network API |
| string_scanner | 1.4.1 | hosted | none | no network | Pure Dart; scanned, no network API |
| term_glyph | 1.2.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| test_api | 0.7.14 | hosted | none | no network | Pure Dart; scanned, no network API |
| typed_data | 1.4.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| url_launcher_linux | 3.2.3 | hosted | linux | no network | Not built into Android or iOS (Linux implementation); scanned, no network API |
| url_launcher_platform_interface | 2.3.2 | hosted | none | no network | Pure Dart; scanned, no network API |
| url_launcher_web | 2.4.3 | hosted | none | no network | Not built into Android or iOS (web implementation); scanned, no network API |
| url_launcher_windows | 3.1.7 | hosted | windows | no network | Not built into Android or iOS (Windows implementation); scanned, no network API |
| uuid | 4.6.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| vector_math | 2.4.4 | hosted | none | no network | Pure Dart; scanned, no network API |
| vm_service | 15.4.0 | hosted | none | no network | Debug and profiling client (`vm_service_io.dart` opens a `WebSocket` to the VM service). Dev dependency of `astro_mobile` for the profiling investigation (ZOD-NFR-005); imported only by `apps/astro_mobile/integration_test/`, never by any `lib/` |
| web | 1.1.2 | hosted | none | no network | Browser bindings (`XMLHttpRequest`, `WebSocket`, `fetch`). Web only; no Zodiann code imports `package:web/` |
| win32 | 6.4.0 | hosted | none | no network | Not built into Android or iOS (Windows implementation); scanned, no network API |
| windows_file_picker | 2.2.0 | hosted | none | no network | Not built into Android or iOS (Windows implementation); scanned, no network API |
| xdg_directories | 1.1.0 | hosted | none | no network | Not built into Android or iOS (Linux implementation); scanned, no network API |
| xml | 7.1.0 | hosted | none | no network | Pure Dart; scanned, no network API |
| yaml | 3.1.4 | hosted | none | no network | Pure Dart; scanned, no network API |

## Added by ZOD-XLS-010 (2026-12-28): `archive` and `posix` enter the app's runtime closure

`packages/shared_export_xlsx` declares `archive` 4.7.1 (ZOD-XLS-001, 2026-12-26) for the Excel export. ZOD-XLS-010 moved the package from `dev_dependencies` to `dependencies` of `apps/astro_mobile` (the Export button calls `buildExportBytes`), so `archive` and its dependency `posix` 6.5.4 are now in the runtime closure (`flutter pub deps --no-dev`: `shared_export_xlsx` -> `archive` 4.7.1 -> `posix` 6.5.4). The sources were read in ZOD-XLS-001 (table below) and the closure audit was repeated here: the closure test and the source scans pass with the two packages in the closure, and the release build was checked (**release APK, `dart run apps/astro_mobile/tool/build_release.dart apk --release`, 2026-12-28**): the APK holds the same native libraries as before (`libapp`, `libastronomy`, `libdartjni`, `libdatastore_shared_counter`, `libflutter`, `libsqlite3`, `libswisseph`; none new); the arm64-v8a `libapp.so` contains the in-memory ZIP codec of `archive` (`package:archive/`, `ZipEncoder`) and **no `package:posix/`, no `isPosixSupported` and no `libSystem`**, so `posix` is in the closure but not linked into the release build and no libc binding is present. A later change that imports `package:archive/archive_io.dart` would link `posix`; the import guard in `shared_export_xlsx` (`test/ooxml/archive_import_test.dart`) fails first.

| Package | Version | Source | Native code | Verdict | Basis |
|---|---|---|---|---|---|
| archive | 4.7.1 | hosted | none | no network | Read from the pub cache source. Depends on `path` and `posix`. No network API in `lib/`: the only `HttpClient` text is in `_docs_templates.dart` (documentation comments, never imported). The disk and `chmod` code (`lib/src/io/`, the `posix` import) is reached only through `package:archive/archive_io.dart`; `package:archive/archive.dart` (the in-memory ZIP codec the export uses) exports nothing from `src/io`. `shared_export_xlsx` imports only `archive.dart`, guarded by `test/ooxml/archive_import_test.dart` |
| posix | 6.5.4 | hosted | dart:ffi | no network | Read from the pub cache source. A libc binding through `dart:ffi` (`DynamicLibrary.open` of libc / `libSystem.dylib` on Linux and macOS; `isPosixSupported` is false when the library cannot be opened). No socket or HTTP use (`isSocket` only reads a file mode). Depends on `ffi` (already audited above), `meta` and `path`. Not imported by the export code, so it is not executed (release APK check above: absent from `libapp.so`) |

## Findings

Hits the scans reported and that were read. Each is an allowlist entry in `dependency_audit_test.dart`; none is a network use by a shipped package.

| File | Pattern | Why it is harmless |
|---|---|---|
| `async/lib/src/async_cache.dart` | `\bfetch\(` | AsyncCache.fetch memoises a callback; not a network call |
| `cross_file/lib/src/types/html.dart` | `\bXMLHttpRequest\b` | web implementation, not built for Android or iOS |
| `dbus/lib/src/dbus_client.dart` | `\bRawSocket\b` | Linux D-Bus over a unix socket, not built for Android or iOS |
| `dbus/lib/src/dbus_server.dart` | `\bRawSocket\b` | Linux D-Bus over a unix socket, not built for Android or iOS |
| `drift/lib/src/web/channel_legacy_dummy.dart` | `dart:html` | web stub, not built for Android or iOS |
| `intl/lib/src/http_request_data_reader.dart` | `\bfetch\(` | loads locale data over http on the web; the app imports neither |
| `intl/lib/src/web.dart` | `\bfetch\(` | web locale data loader; the app does not import it |
| `package_config/lib/src/util_io.dart` | `\bHttpClient\b` | build tooling reads a package config over http; no Zodiann code imports it |
| `sqlite3/lib/src/hook/compile/description.dart` | `\bfetch\(` | build hook (D5): downloads the SQLite library at build time |
| `sqlite3/lib/src/hook/compile/description.dart` | `\bHttpClient\b` | build hook (D5): downloads the SQLite library at build time |
| `sqlite3/lib/src/wasm/js_interop/fetch.dart` | `\bfetch\(` | web (wasm) implementation, not built for Android or iOS |
| `sqlite3/lib/src/wasm/sqlite3.dart` | `\bfetch\(` | web (wasm) implementation, not built for Android or iOS |
| `vm_service/lib/vm_service_io.dart` | `\bWebSocket\b` | debug client; only integration tests import it, never lib/ |
| `web/lib/src/dom/html.dart` | `\bfetch\(` | browser bindings, web only |
| `web/lib/src/dom/websockets.dart` | `\bWebSocket\b` | browser bindings, web only |
| `web/lib/src/dom/xhr.dart` | `\bXMLHttpRequest\b` | browser bindings, web only |
| `web/lib/src/helpers/events/events.dart` | `\bXMLHttpRequest\b` | browser bindings, web only |
| `web/lib/src/helpers/events/events.dart` | `\bWebSocket\b` | browser bindings, web only |
| `web/lib/src/helpers/extensions.dart` | `\bXMLHttpRequest\b` | browser bindings, web only |
| `web/lib/src/helpers/http.dart` | `\bXMLHttpRequest\b` | browser bindings, web only |

One native hit, read: `file_picker_darwin/darwin/file_picker_darwin/Sources/file_picker_darwin/PickerTemporaryFiles.swift` (`URL(` at lines 7, 17, 38 and 56). It is `URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)` wrapped across two lines, a local temporary path. The plugin's Swift sources contain no `URLSession`, `NSURLConnection` or `CFNetwork`. It is allowlisted per file and token.

No other native source, manifest or Gradle file of a closure package matched. The only `INTERNET` declarations are in demo and test apps inside packages: `flutter_timezone/example_agp8`, `jni_flutter/example` and `jni_flutter/android_test_runner`. The scan skips `example*` and `android_test_runner` directories, and they are not part of the plugins.

Allowlist entries are per file and token, not per line: a new hit of an allowlisted token in an allowlisted file is accepted until the package version changes, which forces a re-read through the ledger version check.

**D5. `sqlite3` fetches a library at build time.** `sqlite3` 3.9.1's build hook (`hook/build.dart`, `lib/src/hook/compile/description.dart`) downloads a precompiled SQLite library from `https://github.com/simolus3/sqlite3.dart/releases/download/$RELEASE_TAG/$FILENAME` with an `HttpClient` while the app is **built**, and checks it against the SHA-256 references shipped in the package (`asset_hashes.dart`). The request carries a fixed User-Agent with the release tag and no user data. This is not app runtime traffic. It is a supply-chain fact for ZOD-NFR-016 (the build needs the network and trusts that host plus the shipped hashes). It matches the `sqlite3` entry in `docs/licensing/third-party-inventory.md`.

**`android_file_picker`.** `FileUtils.kt` imports `java.net.URLConnection` (line 31) and uses it once, for `URLConnection.guessContentTypeFromStream` on a byte stream (line 337): an offline magic-number sniff, no connection.

## Version pinning and runtime loading

ZOD-NFR-016 (NFR-R3). Verified at the commit named in `docs/PROGRESS.md`.

**Pinning.** Every package dependency in the root and the ten workspace member pubspecs (`dependencies` and `dev_dependencies`, build tools and build hooks included) is an exact version equal to the one in `pubspec.lock`: 56 constraints were changed from `^x.y.z` and the lock did not change. `test/architecture/pinned_versions_test.dart` fails on a range, a pin that differs from the lock, a missing lock entry, a `git:` or non-pub.dev dependency, a `dependency_overrides` entry, a `path:` outside the workspace, and a lock entry that is not hosted at https://pub.dev or the SDK. Out of scope by design: the `environment:` constraints (the Dart and Flutter toolchains are pinned by `.fvmrc`, 3.50.0, and by CI reading it) and transitive packages (the lock). CI runs `flutter pub get --enforce-lockfile` in all three jobs, and `ci_workflow_test.dart` requires it; the GitHub Actions are pinned to commit SHAs (also asserted there). To upgrade a dependency, edit the exact version, run `pub get`, then follow the checklist above.

**Runtime loading.** `test/architecture/no_runtime_loading_test.dart` fails on `dart:mirrors`, `Isolate.spawnUri`, deferred imports and `loadLibrary`, `DynamicLibrary.open`/`process`/`executable`, and any `http(s)`/`ws(s)` URL in code (comments are ignored, strings are not) in the production sources of the app and packages; on a pubspec asset or font that is not a relative path to a file in the repo; on a dynamic dependency version (`+`, `latest.release`) in the Android Gradle files; on `usesCleartextTraffic` or `networkSecurityConfig` in an Android manifest; and on `UIBackgroundModes` in `Info.plist`. The only exemption (ZOD-XLS-001) is the four OOXML namespace, relationship and content-type identifiers (`http://schemas.openxmlformats.org/...`) that every `.xlsx` part must declare, only on a line of its own that is nothing but an optional `const <name> =`, one of the four exact strings and `;`, and only in the file `packages/shared_export_xlsx/lib/src/ooxml/namespaces.dart` (matched by exact path): they name an XML vocabulary and are never fetched. A longer path on the same host, a query, an adjacent literal on the line, any other URL, or the same string in another file still fails. The scan is per line and is a tripwire: a URL assembled at run time from a non-URL fragment (`ns + '/x'`) has no URL literal to find, and review is what covers that. No other production source uses any of these. The FND-007 guards in `no_network_test.dart` cover `NetworkImage`, `Image.network`, `NetworkAssetBundle`, `package:http`, `package:google_fonts` and `package:webview_flutter` imports, the iOS `NSAppTransportSecurity` key, and the `http`/`dio`/`google_fonts` closure check. Fonts are bundled (`packages/shared_ui/assets/fonts`, ZOD-FND-007).

**Build-time trust points** (not app runtime traffic; see D5 in Findings): the `sqlite3` build hook downloads a precompiled SQLite library from GitHub releases while the app is built and checks it against SHA-256 values shipped in the package; the build also resolves packages from pub.dev and plugin Maven artifacts through Gradle. The release app contains no code fetched after install.

## Analytics and crash reporting

The denylist (Firebase, Sentry, Crashlytics, Bugsnag, AppsFlyer, Amplitude, Mixpanel, PostHog, Segment, Datadog, Instabug, App Center, Matomo, Countly, Adjust, Google Mobile Ads, Google Analytics, Facebook, Branch, OneSignal, Wiredash) matched none of the 158 entries in `pubspec.lock` (dev packages included). It is a tripwire for the future, not a finding. `http` and `web_socket` are in the lock only as dev tooling; `no_network_test.dart` fails if either enters a workspace member's runtime closure.

## Runtime evidence

### Release APK (2026-12-22, tree `69528ba`)

`dart run apps/astro_mobile/tool/build_release.dart apk --release` (pinned SDK; the wrapper adds the build date that an Android release build now requires, ZOD-ABT-001), built, not installed anywhere. Package `com.zodiann.app`.

- **`aapt2 dump permissions`:** the only permission is `com.zodiann.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (androidx's own signature-level permission). No `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` or `CHANGE_NETWORK_STATE`. Android denies socket creation to an app without `INTERNET`.
- **Maven graph** (`./gradlew.bat :app:dependencies --configuration releaseRuntimeClasspath`, 97 artifacts): androidx, Kotlin and kotlinx, `io.flutter`, `com.squareup.okio` (an I/O library that DataStore uses, not a network client), Guava and `relinker`. No Firebase, Play Services, OkHttp, Sentry, Crashlytics, analytics or advertising artifact.
- **Dex** (one `classes.dex`, 1035 classes, `dexdump -l plain`): packages are `io.flutter`, `androidx`, `kotlin`, `dev.fluttercommunity` (share_plus), `com.github.dart_lang` (jni), `com.zodiann` and R8-renamed classes. No class name matches firebase, gms, okhttp, sentry, crashlytics or analytics. R8 renames most classes, so this is supporting evidence; the Maven graph is the stronger one.
- **Native libraries** (arm64-v8a, armeabi-v7a, x86_64): `libapp`, `libflutter`, `libastronomy`, `libswisseph`, `libsqlite3`, `libdartjni`, `libdatastore_shared_counter`. `libsqlite3.so` is now in the APK (the licensing inventory expected this once the saved-squares store was wired in by ZOD-DAT-002); it is the build-time download of D5, bundled and checked against its SHA-256. The other libraries are the app's own ephemeris code, Flutter, the JNI bridge and androidx DataStore.

### Device capture (2026-12-22)

**Setup.** One physical Android 13 phone. The side-by-side debug build `com.zodiann.app.devicetest` (`-PzodiannDeviceTest=true`; the package name was checked with `aapt2 dump badging` before `adb install`). A debug build declares `INTERNET`, so the measurement is of an app that is allowed to use the network; the release permission check above covers enforcement. No emulator. `pm list packages` showed the production app `com.zodiann.app` was **not installed** on this phone (only an earlier copy of the test app was), so there was no production app or data to touch; none was installed, modified or read. Wi-Fi was on. The app was started with `adb shell am start` (no `flutter run`, so no tooling traffic).

**Instrument.** `adb shell dumpsys netstats detail`, read for the test app's UID. Each call polls the kernel counters first. Two sources were read: the persisted `UID stats` history (per bucket `rb`/`tb` bytes, all interfaces, all tags) and the live eBPF map `mAppUidStatsMap` (cumulative bytes and packets per UID since boot). Loopback is not counted.

**Controls.**
1. *Other UID moves.* One page load in Chrome raised Chrome's UID from 4,332,612,047 to 4,332,979,211 bytes received and from 74,363,700 to 74,472,288 sent.
2. *This UID moves.* After the walkthrough, `run-as com.zodiann.app.devicetest` (the app's own UID) ran a `toybox nc` request and a 2-packet ping. `mAppUidStatsMap` then showed the UID at 224 B received and 405 B sent after the first request and at **656 B received (8 packets) and 996 B sent (12 packets)** after the ping, and the UID appeared in `UID stats` and in the `wlan0` interface map. So this instrument registers traffic from exactly this UID.

**Walkthrough** (driven over `adb` and `uiautomator`, app in Hebrew; 21:41Z to 22:05Z):
- *Wheel:* both drag modes; drag in each; step sizes hour, day, week, 30 days; forward and back; play and stop; "now"; a planet row (rotate the wheel to it); the crossings list; a crossing row ("show on the wheel").
- *Side drawer:* open and close, every destination.
- *Square:* modes numbers, dates and date and time; sizes 9, 13, 17, 21 and custom; "show up to today"; select cells; the save button; the Excel export button (no visible action; the Excel export is a later task).
- *Saved squares:* save the current square (name dialog), rename, open, delete with confirmation; the live counter.
- *Settings:* theme (system, dark, light), reduced motion, square defaults (mode, size, step).
- *Your data:* **export** (the app built the backup file and opened the Android share sheet; the sheet offered only messaging, Bluetooth and sharing apps and no local destination, so none was chosen and it was cancelled); **import** (the backup file was copied out of the app's cache with `run-as` to the phone's Download folder, picked through the system file picker, confirmed; "3 squares added, settings replaced", the list went from 3 to 6); **delete all data** (confirmed; the list went to 0).
- *About:* opened (a placeholder screen at this point in the roadmap).
- *Two cold restarts* (`am force-stop`, `am start`).

**Result.** Before: no rows for the test app's UID in `UID stats` or `mAppUidStatsMap`, no counter set. After the walkthrough: **no byte rows** for the UID in either source (only a counter-set registration, which Android creates when an app is in the foreground). **Outbound and inbound bytes during the walkthrough: 0.** Nothing needed investigating; no app-owned traffic was seen.

**What this covers.** All traffic of the test app's own UID on Wi-Fi during a walkthrough of every screen and action that exists in this build, including the import and export code paths, and including the app's own native libraries and plugins (they run in that UID).

**What it does not cover.**
- *Other UIDs.* The share sheet, the file picker, the keyboard and the browser run under their own UIDs and were not measured. The export file was not sent to any destination.
- *Mobile data* was not tested (Wi-Fi only), and *loopback* is not counted.
- *Debug build.* The capture used a debug build; the release build differs by having no `INTERNET` permission, which is the stronger guarantee (release APK evidence above).
- *Screens not built yet* (the About content, the Excel export, the Square's share actions of later tasks) were not exercised because they do not exist yet. A task that adds a feature with data leaving the device must repeat this capture.
- *iOS* was not measured (needs a Mac).
- Counter granularity: byte counts are exact per UID, but `UID stats` history is bucketed; the live map was used to avoid that.

## Not covered

- **iOS runtime.** Audited statically only; the traffic capture needs a Mac (iOS track in `docs/PROGRESS.md`).
- **The Flutter engine and the Dart VM binaries** are trusted and covered only by the release permission check and the traffic capture. The `flutter`, `flutter_localizations`, `flutter_web_plugins`, `flutter_test` and `sky_engine` rows rest on that.
- **Static scans are tripwires.** They read the sources of the packages in the closure, including build hooks (`hook/`) for Dart, but they miss reflection, string-built class names and code fetched at run time. That is why the table is paired with the release APK check and the capture.
- **Reflection, string-built names and the Flutter engine for runtime loading.** `no_runtime_loading_test.dart` reads the production Dart sources; it cannot see code built from strings at run time, and the engine and Dart VM are trusted as above.
- **Transitive packages are pinned by `pubspec.lock`, not by a pubspec.** Only direct dependencies are written as exact versions; the committed lock fixes the rest, and CI refuses a lock that would change (`flutter pub get --enforce-lockfile`).
