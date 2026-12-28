# ZOD-XLS-010 Export Status UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native). Steps use checkbox syntax.

**Goal:** Wire the Square screen's Export button to the real export pipeline: the button is disabled for the export's duration, and a toast cycles through preparing (indeterminate bar), saved (Share action), canceled and error (cause and remedy).

**Architecture:** An app-level `ExportController` (a Riverpod `Notifier<bool>`, `true` while an export runs) reads the Square state, builds the file with `buildExportBytes` (background isolate), then hands it to an injected `ExportDelivery` seam. The toast is driven through `toastControllerProvider` with one handle ended on every path. Real saving and sharing are ZOD-XLS-011 and are only a seam here. The toast component gains an indeterminate progress bar.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned, called by path), Riverpod, `shared_ui` toast, `shared_export_xlsx`, `feature_square`.

**Spec:** EX-6, T-UI-5 (`assets/zodiann-specification.md` lines 212, 670); task `docs/development/excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md`; design `design-reference/zodiann/_source/components.html` lines 178-181.

## Global Constraints

- Builders never run on the UI isolate: use `buildExportBytes` only (ARCH-1).
- A saved, canceled or error toast stays until dismissed; a preparing toast has no timeout and cannot be dismissed, so its handle must end on every path (`try`/`finally`).
- Strings go in `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb` (generated localizations are regenerated and committed as in earlier tasks); no hard-coded UI text.
- Export file name is `exportFileName(mode, size)` (never translated).
- No `share_plus`, `dart:io` file, temp-file or share-sheet code in this task (ZOD-XLS-011).
- Pinned SDK called by path (`$HOME/fvm/versions/3.50.0/bin`), never `fvm.bat`; low memory: run test packages one at a time.
- Public repo: no device ids in docs, commits or PR. Device app id is `com.zodiann.app.devicetest` only, installed with `adb install -r`; never touch `com.zodiann.app`; do not stage `apps/astro_mobile/tool/ui016_preview.dart` or `ui017_preview.dart`.

## Decisions

- **D1 Indeterminate progress (ZOD-UI-011 D6, ZOD-XLS-009 D2).** D6 said determinate only and left the bar to the export task if no fraction exists; ZOD-XLS-009 D2 recorded the owner's decision that this task builds it. Build: `ZodiannToast`/`ZodiannToastSpec` accept a progress toast with `progress == null` meaning indeterminate (new constructor `ZodiannToastSpec.preparingIndeterminate({required message})`); the bar shows a segment sliding along the 3 px track; with `MediaQuery.disableAnimationsOf` it is static (a fixed partial fill). Announcement stays once on appearance (D11). The determinate API is unchanged. Record as an amendment to D6 in the ZOD-UI-011 plan, PROGRESS Technical Decisions and the task Notes.
- **D2 Seam.** `ExportDelivery` (app, `lib/src/export/export_delivery.dart`): `Future<ExportSaveOutcome> save(ExportFile file)` (`saved` | `canceled`; throws `ExportDeliveryException(ExportFailure)` on failure) and `Future<ExportShareOutcome> share(ExportFile file)` (`shared` | `dismissed`). `ExportFile` = `{String name, Uint8List bytes}`. Provider `exportDeliveryProvider`; default `PendingExportDelivery`: `save` returns `saved` and keeps nothing, `share` returns `dismissed` (the toast re-arms). **Limitation:** until ZOD-XLS-011 the "Saved" toast is not backed by a file and Share does nothing.
- **D3 Cancellation.** The isolate cannot be stopped and the preparing toast has no Stop (design). The one genuine path is the user closing the save step: `save` returning `canceled` shows the canceled toast. Nothing claims an interrupted build. No Stop control is added.
- **D4 Errors.** `ExportFailure` = `storageFull`, `unsupported` (an `XlsxExportException`, any problem), `unexpected` (anything else, also reported through `FlutterError.reportError`). Each maps to one ARB message with cause and remedy; storage text is the design's "not enough storage space. Free some space and try again."
- **D5 Texts of the file.** Sheet names/texts use the package defaults (English, left to right). ZOD-XLS-016 localizes them; the toast strings are localized now.
- **D6 Dependency.** `shared_export_xlsx` moves to `dependencies` in `apps/astro_mobile/pubspec.yaml` (it is imported from `lib`), then the full closure audit is repeated.
- **D7 Time.** `exportedAt = localWallClock(squareClockProvider(), squareTimeZoneProvider)` (UTC-flagged wall fields, as `buildExportWorkbook` requires); `SquareSheetInput.fromConfig(squareConfigFromState(...), zone:)`.

## Review Focus

- Double tap / rapid second tap while running: only one export starts (the in-flight flag is set synchronously before any `await`).
- Square state changes while preparing: the export uses the snapshot taken at tap time.
- Builder throws (`XlsxExportException`, `ArgumentError`, isolate error): error toast, button re-enabled, no stuck preparing toast.
- Delivery throws or the screen/container is disposed mid-export: handle ended, no exception after dispose.
- Share dismissed: action re-armed, no error toast; saved toast dismissed by user does not affect a later export.

## File Structure

- Create `apps/astro_mobile/lib/src/export/export_delivery.dart`: seam types, `PendingExportDelivery`, `exportDeliveryProvider`.
- Create `apps/astro_mobile/lib/src/export/export_failure.dart`: `ExportFailure`, `ExportDeliveryException`, `exportFailureOf(Object)`.
- Create `apps/astro_mobile/lib/src/export/export_controller.dart`: `exportInFlightProvider`, `exportBuilderProvider` (default `buildExportBytes`), `exportSquareProvider` (the run function).
- Modify `apps/astro_mobile/lib/src/navigation/app_shell.dart`: Export action `onPressed` enabled unless in flight.
- Modify `packages/shared_ui/lib/src/widgets/zodiann_toast.dart`, `zodiann_toast_controller.dart` (indeterminate), ARB files + generated localizations.
- Modify `apps/astro_mobile/pubspec.yaml`, `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`.
- Tests: `packages/shared_ui/test/widgets/toast_test.dart`, `toast_controller_test.dart`; `apps/astro_mobile/test/export/*`, `test/app_shell_test.dart`, architecture test in `test/architecture/` (workspace root `test/architecture` is the existing location: confirm path in Task 5); `apps/astro_mobile/integration_test/export_status_test.dart`.

### Task 1: Indeterminate progress toast (shared_ui)

**Files:** modify `zodiann_toast.dart`, `zodiann_toast_controller.dart`, `zodiann_toast_host.dart` if it reads `progress`; test `toast_test.dart`, `toast_controller_test.dart`, `toast_host_test.dart`.

**Interfaces:** Produces `ZodiannToastSpec.preparingIndeterminate({required String message})` (kind `progress`, `progress == null`); `ZodiannToast(kind: progress, progress: null)` is valid and draws an indeterminate bar.

- [ ] **Step 1: Failing tests.** `toast_test.dart`: "an indeterminate progress toast builds and shows no fraction fill", "indeterminate bar is static under disableAnimations" (the fill widget's width factor is the fixed value and `tester.pumpAndSettle()` completes), "indeterminate bar animates otherwise" (fill alignment changes between two pumps); "a terminal toast with a null progress still asserts nothing about progress" unchanged. `toast_controller_test.dart`: "preparingIndeterminate has kind progress, null progress, no action, no dismiss"; "an indeterminate preparing updates to saved on the same handle". Host test: the indeterminate toast is announced once.
- [ ] **Step 2:** run `flutter test test/widgets/toast_test.dart test/widgets/toast_controller_test.dart` in `packages/shared_ui`; expected FAIL (constructor missing / assertion).
- [ ] **Step 3: Implement.** Relax the progress assertion to `progress == null || (0..1)` for the progress kind; add the spec constructor; `_ProgressBar` takes `double? fraction`: null renders a `FractionallySizedBox` segment (0.3 wide) driven by a repeating `AnimationController` (1.2 s) under `Align`, static at the start when `MediaQuery.disableAnimationsOf(context)`; dispose the controller.
- [ ] **Step 4:** the same command passes, then the whole `shared_ui` suite.
- [ ] **Step 5:** `dart format`, `flutter analyze`; commit `feat(ZOD-XLS-010): indeterminate progress toast`.

### Task 2: Export strings

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, regenerated `zodiann_localizations*.dart`; test `apps/astro_mobile/test/l10n_test.dart` (existing key-parity test).

**Interfaces:** Produces localization keys: `exportPreparing(name)`, `exportSaved(name)`, `exportShare`, `exportCanceled`, `exportErrorStorage`, `exportErrorUnsupported`, `exportErrorUnexpected` (each error string states cause and remedy; English per the design: "Export failed: not enough storage space. Free some space and try again."). Dismiss reuses `toastDismiss`. Each key has a description.

- [ ] **Step 1:** add keys to English and Hebrew ARB (Hebrew translation, same placeholders); run the l10n parity test.
- [ ] **Step 2:** regenerate with the project's l10n command (see how `app_*.arb` generated files were produced: `flutter gen-l10n` in `packages/shared_ui`); the parity and generated-fresh tests pass.
- [ ] **Step 3:** commit `feat(ZOD-XLS-010): export toast strings`.

### Task 3: Export failure mapping and the delivery seam

**Files:** create `export_failure.dart`, `export_delivery.dart`; test `apps/astro_mobile/test/export/export_failure_test.dart`, `export_delivery_test.dart`.

**Interfaces:** Produces `enum ExportFailure { storageFull, unsupported, unexpected }`; `ExportFailure exportFailureOf(Object error)`: `ExportDeliveryException` -> its failure, `XlsxExportException` -> `unsupported`, a `StorageException` or a `FileSystemException` whose message/osError indicates no space -> `storageFull` (the check must not import `dart:io` into feature code; use the existing `shared_storage` `StorageException` kind only), anything else -> `unexpected`. `final class ExportFile {name, bytes}`; `enum ExportSaveOutcome { saved, canceled }`; `enum ExportShareOutcome { shared, dismissed }`; `abstract interface class ExportDelivery`; `PendingExportDelivery`; `exportDeliveryProvider`.

- [ ] **Step 1: Failing tests:** mapping per type (`XlsxExportException(anchorBefore1900,…)` -> unsupported; `ExportDeliveryException(storageFull)` -> storageFull; `StateError` -> unexpected); `PendingExportDelivery.save` returns `saved`, `share` returns `dismissed`; default provider yields `PendingExportDelivery`.
- [ ] **Step 2:** run, expect FAIL. **Step 3:** implement. **Step 4:** run, PASS. **Step 5:** commit `feat(ZOD-XLS-010): export failure mapping and delivery seam`.

### Task 4: The export run and the toast states

**Files:** create `export_controller.dart`; test `apps/astro_mobile/test/export/export_controller_test.dart`.

**Interfaces:** Consumes Task 1-3, `squareStateProvider`, `squareTimeZoneProvider`, `squareClockProvider`, `toastControllerProvider`, `ZodiannLocalizations` (passed in as a function `ZodiannLocalizations Function()` obtained from the context at tap: the provider is `exportSquareProvider: Provider<Future<void> Function(ZodiannLocalizations)>`). Produces `exportInFlightProvider: NotifierProvider<ExportInFlight, bool>`; `exportBuilderProvider: Provider<ExportBuilder>` where `typedef ExportBuilder = Future<Uint8List> Function(SquareSheetInput, {required DateTime exportedAt})`, default wraps `buildExportBytes`.

Flow of `run(l)`: return at once if in flight; set in flight (sync); snapshot state, name `exportFileName(mode,size)`; `handle = toast.show(preparingIndeterminate(exportPreparing(name)))`; in `try`: build input, bytes, `ExportFile`, `delivery.save`; `saved` -> `handle.update(saved(exportSaved(name), shareLabel: exportShare, onShare: …, dismissLabel: toastDismiss))`, whose `onShare` calls `delivery.share`, on `dismissed` or a throw calls `handle.rearmAction()` (a throw also reports via `FlutterError.reportError`); `canceled` -> `canceled` toast; catch -> `error` toast by `exportFailureOf`, unexpected also reported; `finally`: if the handle is still a progress toast (a path that updated nothing) replace it with an error toast, then clear in flight only `if (ref.mounted)`.

- [ ] **Step 1: Failing tests** (fake builder, fake delivery, real `ProviderContainer`, toast controller entries inspected): preparing toast shown with the file name while the builder is pending and in flight is true; success -> saved toast with Share, in flight false; second `run` while pending starts nothing (builder called once); save `canceled` -> canceled toast; builder throws `XlsxExportException` -> error toast with the unsupported text, in flight false; builder throws `StateError` -> unexpected text and a reported FlutterError; delivery throws `ExportDeliveryException(storageFull)` -> storage text; Share tap calls `share` once with the same file; share `dismissed` re-arms (action usable again); share throws -> re-armed and reported; state changed during the build does not change the file name or input (snapshot); container disposed mid-build -> no exception and no pending toast left; saved toast dismissed by the user then a new run works; no preparing toast remains after any path (assert no `progress` entry).
- [ ] **Step 2:** run `flutter test test/export` in `apps/astro_mobile`; expect FAIL.
- [ ] **Step 3:** implement per the flow above.
- [ ] **Step 4:** PASS. **Step 5:** commit `feat(ZOD-XLS-010): export run and toast states`.

### Task 5: Wire the Export button; dependency move and architecture guards

**Files:** modify `app_shell.dart` (convert to `ConsumerStatefulWidget`; the Export `ZodiannTopBarAction.onPressed` = `inFlight ? null : () => ref.read(exportSquareProvider)(l)`), `apps/astro_mobile/pubspec.yaml`; tests `test/app_shell_test.dart`, `test/export/export_button_test.dart`, architecture test (add to the existing architecture suite).

- [ ] **Step 1: Failing tests:** on the Square route the Export action is enabled; tapping it with a pending fake builder shows the preparing toast and the button's `onPressed` is null (non-interactive, semantics disabled) and a second tap does nothing; after completion the saved toast shows and the button is enabled; other routes have no Export action; existing shell tests keep passing with the consumer shell. Architecture tests: `lib/src/export/` imports neither `share_plus`, `dart:io`, nor `package:path_provider`; builders are only reached through `buildExportBytes` (no import of `buildExportWorkbook` from the app); `apps/astro_mobile/pubspec.yaml` lists `shared_export_xlsx` under `dependencies`, not `dev_dependencies`.
- [ ] **Step 2:** run, FAIL. **Step 3:** implement; run `flutter pub get`. **Step 4:** PASS, plus the whole `astro_mobile` suite. **Step 5:** commit `feat(ZOD-XLS-010): wire the Export button`.

### Task 6: Runtime-closure audit

**Files:** `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`, About licence list if the closure changes, `docs/development/excel-export/ZOD-XLS-011` Note only if needed.

- [ ] **Step 1:** resolve the app's runtime closure (`flutter pub deps --no-dev` and the release build's resolved packages) and confirm `archive` and `posix` are in it with their versions and licences; compare with what the audit documents list; check the licence-list test (it was noted to fail until the About licence for `archive` exists: add the licence tag/entry as the XLS-001 carry-over states if the test requires).
- [ ] **Step 2:** `flutter build apk --release` (host, no signing needed beyond the project's debug signing config; the build must succeed); inspect the built APK dependencies/licences per the audit's own checklist (network/script paths: `archive` and `posix` have no network code; confirm with the architecture/privacy tests). Record versions, results and the commit.
- [ ] **Step 3:** run the privacy/dependency tests (`test/architecture`, `tool` audit tests) and commit `docs(ZOD-XLS-010): repeat the runtime-closure audit`.

### Task 7: Device verification

**Files:** create `apps/astro_mobile/integration_test/export_status_test.dart`.

- [ ] **Step 1:** write an integration test that pumps the real app on the Square route with a fake `ExportDelivery` (saved, then canceled, then throwing) and the real `buildExportBytes`; it taps Export, checks the preparing toast and disabled button, the saved toast, the canceled toast and the error toast, and that the produced bytes unzip to the three sheet names (`Square`, `Cell list`, `Details`) plus the hidden helper.
- [ ] **Step 2:** on the connected phone only (`-d <device id>`, no emulator): `flutter build apk --debug -PzodiannDeviceTest=true`, check the package with `aapt dump badging` (`com.zodiann.app.devicetest`), `adb install -r`; run the integration test with the same flavor id; then launch the app by `zodiann://square` and exercise the default `PendingExportDelivery` flow by hand (tap Export, see preparing, saved, dismiss). Never install over or uninstall `com.zodiann.app`; if the test runner would use the production id, stop and report.
- [ ] **Step 3:** scan the log for crash/ANR/overflow; record model, Android version, API level, ABI (no serial).

### Task 8: Documentation, final verification, review, PR

- [ ] Update the task file (criteria: 2 and 3 ticked with evidence; criterion 1 left open with a Note: the share half is ZOD-XLS-011; the "Saved" toast is not backed by a file until then), `TASKS.md` status, `PROGRESS.md` (current task, plan path, decisions D1-D7, verification with commands, results and commit, git state), the ZOD-UI-011 plan D6 amendment, ZOD-XLS-011 Note (what the seam expects; re-arm contract; temp cleanup).
- [ ] Full verification, one package at a time: `dart format --set-exit-if-changed`, `melos run lint`, `dart test test/architecture`, `flutter test` for `shared_ui`, `feature_square`, `apps/astro_mobile`, `dart test` for `shared_export_xlsx`; CI parity per `.github/workflows`.
- [ ] Independent whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first; scan `git log -p origin/main..HEAD` for device ids; push; `gh pr create` into `main` (no merge); add the PR link to PROGRESS in a follow-up commit.
