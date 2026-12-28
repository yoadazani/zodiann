# ZOD-XLS-010 Export Status UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native). Steps use checkbox syntax.

**Goal:** Wire the Square screen's Export button to the real export pipeline: the button is disabled for the export's duration, and a toast cycles through preparing (indeterminate bar), saved (Share action), canceled and error (cause and remedy).

**Architecture:** An app-level `ExportController` (a Riverpod `Notifier<bool>`, `true` while an export runs, with a `run(ZodiannLocalizations l)` method) reads the Square state, builds the file with `buildExportBytes` (background isolate), then hands it to an injected `ExportDelivery` seam. The toast is driven through `toastControllerProvider` with one handle ended on every path. Real saving and sharing are ZOD-XLS-011 and are only a seam here. The toast component gains an indeterminate progress bar.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned, called by path), Riverpod 3.5.0, `shared_ui` toast, `shared_export_xlsx`, `feature_square`.

**Spec:** EX-6, T-UI-5 (`assets/zodiann-specification.md` lines 212, 670); task `docs/development/excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md`; design `design-reference/zodiann/_source/components.html` lines 178-181.

## Global Constraints

- Builders never run on the UI isolate: use `buildExportBytes` only (ARCH-1).
- A saved, canceled or error toast stays until dismissed; a preparing toast has no timeout and cannot be dismissed, so its handle must end on every path (`try`/`finally`).
- Strings go in `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb` (generated localizations regenerated and committed); no hard-coded UI text.
- Export file name is `exportFileName(mode, size)` (never translated).
- No `share_plus`, `dart:io` file, temp-file or share-sheet code in this task (ZOD-XLS-011).
- Pinned SDK called by path (`$HOME/fvm/versions/3.50.0/bin`), never `fvm.bat`; low memory: run test packages one at a time.
- Public repo: no device ids in docs, commits or PR. Device app id is `com.zodiann.app.devicetest` only, installed with `adb install -r`; never touch `com.zodiann.app`; do not stage `apps/astro_mobile/tool/ui016_preview.dart` or `ui017_preview.dart`.

## Decisions

- **D1 Indeterminate progress (ZOD-UI-011 D6, ZOD-XLS-009 D2).** D6 said determinate only and left the bar to a later task if the export cannot report a fraction; ZOD-XLS-009 D2 recorded that this task builds it. Build: a progress toast may have `progress == null`, meaning indeterminate (new constructor `ZodiannToastSpec.preparingIndeterminate({required message})`); the bar shows a segment sliding along the 3 px track; under `MediaQuery.disableAnimationsOf` it is static (a fixed partial fill). The announcement stays once on appearance (D11). The determinate API is unchanged. Record the amendment to D6 in the ZOD-UI-011 plan, PROGRESS Technical Decisions and the task Notes.
- **D2 Seam.** `ExportDelivery` (app, `lib/src/export/export_delivery.dart`): `Future<ExportSaveOutcome> save(ExportFile file)` (`saved` | `canceled`; throws `ExportDeliveryException(ExportFailure)` on failure) and `Future<ExportShareOutcome> share(ExportFile file)` (`shared` | `dismissed`). `ExportFile` = `{String name, Uint8List bytes}`. Provider `exportDeliveryProvider`; default `PendingExportDelivery`: `save` returns `saved` and keeps nothing, `share` returns `dismissed` (the toast re-arms).
- **D3 Cancellation.** The isolate cannot be stopped and the preparing toast has no Stop (design). The one genuine path is the user closing the save step: `save` returning `canceled` shows the canceled toast. Nothing claims an interrupted build. No Stop control is added.
- **D4 Errors.** `ExportFailure` = `storageFull`, `unsupported` (an `XlsxExportException`), `unexpected` (anything else, also reported through `FlutterError.reportError`). Each maps to one ARB message with cause and remedy; the storage text is the design's "not enough storage space. Free some space and try again."
- **D5 Texts of the file.** Sheet names and texts use the package defaults (English, left to right). ZOD-XLS-016 localizes them; the toast strings are localized now.
- **D6 Dependency.** `shared_export_xlsx` moves to `dependencies` in `apps/astro_mobile/pubspec.yaml` (imported from `lib`), then the full closure audit is repeated.
- **D7 Input and time.** `nowUtc = ref.read(squareClockProvider)()` (UTC); `config = squareConfigFromState(state, id: 'export', name: exportFileName(state.mode, state.size), nowUtc: nowUtc)`; `input = SquareSheetInput.fromConfig(config, zone: zone)` with `zone` from `squareTimeZoneProvider`; `exportedAt = localWallClock(nowUtc, zone)` (UTC-flagged wall fields, as `buildExportWorkbook` requires). An `ArgumentError` from the builder or `fromConfig` is a programming error and maps to `unexpected`.
- **D8 Status and release.** Criterion 1 (T-UI-5, a saved file that opens in Excel) needs the real file and is closed by ZOD-XLS-011, as decided (seam only). Task status: "Implemented, host and device verified; criterion 1 open until ZOD-XLS-011"; criteria 2 and 3 are ticked. ZOD-XLS-011 proceeds from this branch's seam. Because the default `PendingExportDelivery` shows "Saved" with no file behind it, **this work must not ship in a release before ZOD-XLS-011**: state it in a comment on `PendingExportDelivery` and `exportDeliveryProvider`, in PROGRESS Blockers and in the ZOD-XLS-011 Note.
- **D9 Dispose safety.** `run` reads the toast controller, delivery, builder, state, zone, clock and localizations **before the first `await`**; after any `await` it touches only those captured objects and `ref.mounted` (for the in-flight flag). The toast controller's disposed handling (`show` returns an inactive handle, `update` returns false) makes the captured controller safe. Localizations are captured at tap time; a locale change during an export leaves that export's texts in the old language (accepted).

## Review Focus

- Rapid second tap while running: only one export starts (the in-flight flag is set synchronously before any `await`).
- Square state changes while preparing: the export uses the snapshot taken at tap time.
- Builder throws (`XlsxExportException`, `ArgumentError`, isolate error): error toast, button re-enabled, no stuck preparing toast.
- Delivery throws, or the container is disposed mid-export: handle ended, no exception after dispose.
- Share dismissed: action re-armed, no error toast; a user-dismissed saved toast does not affect a later export.

## File Structure

- Create `apps/astro_mobile/lib/src/export/export_delivery.dart`: seam types, `PendingExportDelivery`, `exportDeliveryProvider`.
- Create `apps/astro_mobile/lib/src/export/export_failure.dart`: `ExportFailure`, `ExportDeliveryException`, `exportFailureOf(Object)`.
- Create `apps/astro_mobile/lib/src/export/export_controller.dart`: `ExportController`, `exportControllerProvider`, `exportBuilderProvider` (default `buildExportBytes`).
- Modify `apps/astro_mobile/lib/src/navigation/app_shell.dart`: Export action enabled unless in flight.
- Modify `packages/shared_ui/lib/src/widgets/zodiann_toast.dart`, `zodiann_toast_controller.dart`, `zodiann_toast_host.dart` if it reads `progress`; ARB files and generated localizations.
- Modify `apps/astro_mobile/pubspec.yaml`, `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`.
- Tests: `packages/shared_ui/test/widgets/toast_test.dart`, `toast_controller_test.dart`, `toast_host_test.dart`; `apps/astro_mobile/test/export/*`, `apps/astro_mobile/test/navigation/top_bar_shell_test.dart`, `test/architecture/export_guards_test.dart` (workspace root); `apps/astro_mobile/integration_test/export_status_test.dart`.

### Task 1: Indeterminate progress toast (shared_ui)

**Files:** modify `zodiann_toast.dart`, `zodiann_toast_controller.dart`, `zodiann_toast_host.dart` if needed; tests `toast_test.dart`, `toast_controller_test.dart`, `toast_host_test.dart`.

**Interfaces:** Produces `ZodiannToastSpec.preparingIndeterminate({required String message})` (kind `progress`, `progress == null`); `ZodiannToast(kind: progress, progress: null)` is valid and draws an indeterminate bar.

- [ ] **Step 1: Failing tests.** `toast_test.dart`: "an indeterminate progress toast draws the indeterminate bar (found by its key)"; "the indeterminate bar is static under disableAnimations" (`pumpAndSettle` completes, segment at its fixed place); "the indeterminate bar moves otherwise" (segment alignment differs between two `pump(Duration)` calls). `toast_controller_test.dart`: "preparingIndeterminate has kind progress, null progress, no action, no dismiss"; "an indeterminate preparing updates to saved on the same handle". `toast_host_test.dart`: the indeterminate toast is announced once.
- [ ] **Step 2:** `flutter test test/widgets/toast_test.dart test/widgets/toast_controller_test.dart test/widgets/toast_host_test.dart` in `packages/shared_ui`; expect FAIL.
- [ ] **Step 3: Implement.** In `zodiann_toast.dart`: relax the assertion (lines 55-58) to `kind == progress ? progress == null || (0..1) : progress == null`; draw the bar whenever `kind == ZodiannToastKind.progress` (line 139 draws it only for a non-null fraction, so relaxing the assertion alone would draw no bar); give the indeterminate bar `Key('zodiann-toast-indeterminate-bar')`; `_ProgressBar` takes `double? fraction` and becomes a `StatefulWidget` with `SingleTickerProviderStateMixin`: null renders a `FractionallySizedBox` segment (0.3 wide) driven by a repeating `AnimationController` (1.2 s) under `Align`; `didChangeDependencies` stops the controller and shows the segment static at the start under `MediaQuery.disableAnimationsOf`, and starts it otherwise; dispose the controller. Update the doc comments ("no animation", class docs, the `ZodiannToastKind.progress` doc). **Consequence for all later tests:** a repeating ticker makes `pumpAndSettle` time out while an indeterminate toast is on screen, so those tests use `pump(Duration)`.
- [ ] **Step 4:** the same command passes, then the whole `shared_ui` suite.
- [ ] **Step 5:** `dart format`, `flutter analyze`; commit `feat(ZOD-XLS-010): indeterminate progress toast`.

### Task 2: Export strings

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, regenerated `zodiann_localizations*.dart`.

**Interfaces:** Produces keys `exportPreparing(name)`, `exportSaved(name)`, `exportShare`, `exportCanceled`, `exportErrorStorage`, `exportErrorUnsupported`, `exportErrorUnexpected` (each error string states cause and remedy; English per the design, e.g. "Export failed: not enough storage space. Free some space and try again."). Dismiss reuses `toastDismiss`. Each key has a description.

- [ ] **Step 1:** add the keys to the English and Hebrew ARB files; regenerate with the command the package already uses (`flutter gen-l10n` in `packages/shared_ui`).
- [ ] **Step 2:** `dart test test/architecture` at the repo root (`l10n_key_parity_test.dart`, `arb_keys_test.dart`, the no-text-literals and sentence-case tests all apply to the new strings) and `apps/astro_mobile/test/l10n_test.dart` pass.
- [ ] **Step 3:** commit `feat(ZOD-XLS-010): export toast strings`.

### Task 3: Export failure mapping and the delivery seam

**Files:** create `export_failure.dart`, `export_delivery.dart`; tests `apps/astro_mobile/test/export/export_failure_test.dart`, `export_delivery_test.dart`.

**Interfaces:** Produces `enum ExportFailure { storageFull, unsupported, unexpected }`; `ExportDeliveryException(ExportFailure)`; `ExportFailure exportFailureOf(Object error)`: `ExportDeliveryException(f)` -> `f`; `StorageException` with `StorageFailureKind.full` -> `storageFull`; `XlsxExportException` -> `unsupported`; everything else, `ArgumentError` included -> `unexpected`. Real file errors are mapped inside ZOD-XLS-011's delivery, which throws `ExportDeliveryException`. Also `final class ExportFile {name, bytes}`; `enum ExportSaveOutcome { saved, canceled }`; `enum ExportShareOutcome { shared, dismissed }`; `abstract interface class ExportDelivery`; `PendingExportDelivery` and `exportDeliveryProvider`, both with a comment that this default shows "Saved" with no file and must be replaced by ZOD-XLS-011 before any release (D8).

- [ ] **Step 1: Failing tests:** mapping per type (`XlsxExportException(anchorBefore1900, ...)` -> unsupported; `ExportDeliveryException(storageFull)` -> storageFull; `StorageException(full)` -> storageFull; `ArgumentError` -> unexpected; `StateError` -> unexpected); `PendingExportDelivery.save` returns `saved`, `share` returns `dismissed`; the default provider yields `PendingExportDelivery`.
- [ ] **Step 2:** run, expect FAIL. **Step 3:** implement. **Step 4:** run, PASS. **Step 5:** commit `feat(ZOD-XLS-010): export failure mapping and delivery seam`.

### Task 4: The export run and the toast states

**Files:** create `export_controller.dart`; test `apps/astro_mobile/test/export/export_controller_test.dart`.

**Interfaces:** Consumes Tasks 1-3, `squareStateProvider`, `squareTimeZoneProvider`, `squareClockProvider`, `toastControllerProvider`. Produces `exportControllerProvider: NotifierProvider<ExportController, bool>` (state `true` while running) with `Future<void> run(ZodiannLocalizations l)`, which never throws (D9); `typedef ExportBuilder = Future<Uint8List> Function(SquareSheetInput, {required DateTime exportedAt})` and `exportBuilderProvider` (default wraps `buildExportBytes`).

Flow of `run(l)`: return at once if the state is `true`; set it `true` synchronously; capture everything (D9) and snapshot the Square state; `handle = toast.show(preparingIndeterminate(exportPreparing(name)))`; in `try`: build `config` and `input` (D7), bytes, `ExportFile`, `delivery.save`; `saved` -> update to `saved(exportSaved(name), shareLabel: exportShare, onShare: ..., dismissLabel: toastDismiss)`, whose `onShare` calls `delivery.share` once; on `dismissed` or a throw it calls `handle.rearmAction()` (a throw is also reported); `canceled` -> `canceled` toast. `catch (on Object)` shows the error toast chosen by `exportFailureOf` and reports an `unexpected` failure through `FlutterError.reportError`. `finally`: if a local `ended` flag is still false (a throw inside the success handling, such as the text lookup) update the handle to the unexpected error toast; then set the state to `false` only `if (ref.mounted)`. Every toast update sets `ended = true`.

- [ ] **Step 1: Failing tests** (fake builder, fake delivery, real `ProviderContainer`, toast controller entries inspected; the produced `SquareSheetInput` equals `SquareSheetInput.fromConfig(config, zone: zone)` for numbers, dates and datetime): preparing toast shown with the file name while the builder is pending and the state is true; success -> saved toast with Share, state false; a second `run` while pending starts nothing (builder called once); save `canceled` -> canceled toast; builder throws `XlsxExportException` -> error toast with the unsupported text, state false; builder throws `StateError` -> unexpected text and a reported FlutterError; delivery throws `ExportDeliveryException(storageFull)` -> storage text; Share tap calls `share` once with the same file; share `dismissed` re-arms (action usable again); share throws -> re-armed and reported; state changed during the build does not change the file name or input (snapshot); container disposed mid-build -> no exception (the builder's later completion does not throw) and no pending toast left; a localizations stub whose `exportSaved` throws -> the preparing toast still ends as an error; saved toast dismissed by the user, then a new run works; no `progress` toast remains after any path.
- [ ] **Step 2:** `flutter test test/export` in `apps/astro_mobile`; expect FAIL. **Step 3:** implement. **Step 4:** PASS. **Step 5:** commit `feat(ZOD-XLS-010): export run and toast states`.

### Task 5: Wire the Export button, move the dependency, repeat the audit (one commit)

**Files:** modify `app_shell.dart` (convert to `ConsumerStatefulWidget`; the Export `ZodiannTopBarAction.onPressed` is `inFlight ? null : () => unawaited(ref.read(exportControllerProvider.notifier).run(l))`), `apps/astro_mobile/pubspec.yaml`, `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`; tests `apps/astro_mobile/test/navigation/top_bar_shell_test.dart`, `apps/astro_mobile/test/export/export_button_test.dart`, `test/architecture/export_guards_test.dart`. The pubspec move, the wiring and the ledgers are **one commit**, because the dependency, closure and inventory architecture tests fail until the ledgers match.

- [ ] **Step 1: Failing tests:** on the Square route the Export action is enabled; tapping it with a pending fake builder shows the preparing toast (tests use `pump(Duration)`, not `pumpAndSettle`), the button's `onPressed` is null (non-interactive, semantics disabled) and a second tap does nothing; after completion the saved toast shows and the button is enabled; other routes have no Export action; existing shell tests keep passing with the consumer shell. `export_guards_test.dart`: `lib/src/export/` imports neither `share_plus`, `dart:io` nor `path_provider`; the app does not import `buildExportWorkbook` (only `buildExportBytes`); `apps/astro_mobile/pubspec.yaml` lists `shared_export_xlsx` under `dependencies`, not `dev_dependencies`.
- [ ] **Step 2:** run, FAIL. **Step 3:** implement; update the `AppShell` class doc (Export is enabled on the Square route and disabled while an export runs; Save stays disabled); `flutter pub get`.
- [ ] **Step 4 (audit):** run `dart test test/architecture` and read the failing dependency, closure, inventory and licence-list tests by name; update the ledgers (the "not in the app closure" wording for `archive` 4.7.1 and `posix` 6.5.4) and the About licence tag for `archive` if the licence-list test requires it, until they pass. Confirm `archive` and `posix` in the resolved closure (`flutter pub deps --no-dev`) and build `flutter build apk --release` successfully; record versions, results and the commit. Then the whole `astro_mobile` suite.
- [ ] **Step 5:** commit `feat(ZOD-XLS-010): wire the Export button and repeat the closure audit`.

### Task 6: Device verification

**Files:** create `apps/astro_mobile/integration_test/export_status_test.dart`.

- [ ] **Step 1:** an integration test that pumps the real app on the Square route with a fake `ExportDelivery` (saved, then canceled, then throwing) and the real `buildExportBytes`; it taps Export and checks (with `pump(Duration)`) the preparing toast and disabled button, the saved, canceled and error toasts, and that the bytes the fake delivery received start with `PK`, are non-empty and carry the name `exportFileName(mode, size)`. Sheet content stays covered by the `shared_export_xlsx` tests; the app gets no `archive` import.
- [ ] **Step 2:** reuse the mechanism of `integration_test/export_budget_test.dart` (ZOD-XLS-009; read how it was run in PROGRESS Verification). First `adb shell pm list packages` (read-only). On the connected phone only (`-d <device id>`, no emulator): `flutter build apk --debug -PzodiannDeviceTest=true`, check the package with `aapt dump badging` (`com.zodiann.app.devicetest`), `adb install -r`; run the integration test with that id; then launch by `zodiann://square` and exercise the default `PendingExportDelivery` flow by hand (Export, preparing, saved, dismiss). Never install over or uninstall `com.zodiann.app`; if a runner would use the production id, stop and report.
- [ ] **Step 3:** scan the log for crash, ANR and overflow; record model, Android version, API level, ABI (no serial).

### Task 7: Documentation, final verification, review, PR

- [ ] Update the task file (criteria 2 and 3 ticked with evidence; criterion 1 open with a Note that it closes with ZOD-XLS-011, D8), `TASKS.md` status, `PROGRESS.md` (current task, plan path, decisions D1-D9, the release blocker of D8, verification with commands, results and commit, git state), the ZOD-UI-011 plan D6 amendment, and a ZOD-XLS-011 Note (what the seam expects, the re-arm contract, temp cleanup, that the default delivery must be replaced).
- [ ] Full verification, one package at a time: `dart format --set-exit-if-changed`, `melos run lint`, `dart test test/architecture`, `flutter test` for `shared_ui`, `feature_square`, `apps/astro_mobile`, `dart test` for `shared_export_xlsx`; CI parity per `.github/workflows`.
- [ ] Independent whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first; scan `git log -p origin/main..HEAD` for device ids (`grep -cF`, never `-i`); push; `gh pr create` into `main` (no merge); add the PR link to PROGRESS in a follow-up commit.

## Plan review

**Round 1 (comprehensive):** verdict "Needs user decision" (no Critical).

- I1 config call incomplete: applied (D7, Task 4 test).
- I2 controller shape and dispose safety: applied (Architecture, D9, Task 4).
- I3 toast render guard, ticker, `pumpAndSettle`: applied (Task 1, Task 5).
- I4 failure mapping contradiction: applied (Task 3; `FileSystemException` dropped).
- I5 `finally` fallback: applied (Task 4, `ended` flag, test).
- I6 wrong l10n test names: applied (Task 2).
- I7 commit order leaves CI red: applied (the draft's Tasks 5 and 6 merged into Task 5, Step 4).
- I8 `archive` not an app dependency: applied, option (a) (Task 6).
- I9 "Saved" with no file: applied (D8, comments, PROGRESS Blockers, XLS-011 Note); no CI marker is possible before ZOD-XLS-011.
- M1-M4: applied (D9, `unawaited`, dispose test, device mechanism).
- U1 status while criterion 1 stays open: settled by the owner's seam-only decision (D8); XLS-011 proceeds from this branch's seam.

- M5, M6 (round 2): applied.

**Round 2 (focused):** verdict Approve; no Critical or Important findings; all round-1 findings confirmed resolved. M5 (stale task number in this log) and M6 (update the AppShell class doc in Task 5 Step 3) applied.

## Implementation notes

- The pubspec move came with Task 3's commit (the seam's `lib` code imports `shared_export_xlsx`); the ledger updates, the About licence tag for `archive` and the wiring followed in Task 5's commit. Intermediate commits therefore carry a ledger that is one commit behind; the branch head is consistent.
- The About licence-list test required an `archive` tag (`kAboutLicenses`, now 23 tags), as the ZOD-XLS-001 hand-off predicted.
- The release build needs `dart run apps/astro_mobile/tool/build_release.dart apk --release` (it supplies the build date); a plain `flutter build apk --release` fails by design.
- The on-device test runs as the application entry (`-t integration_test/export_status_test.dart`) and is read from logcat, as ZOD-XLS-009's was. The test app keeps its saved language (Hebrew on the phone), so the test reads its strings from the app's own localizations.
- A review of the first controller draft found its `finally` fallback unreachable (`ended` was set before the work that can throw); fixed with a test that fails without the fix ("when even the error text fails the preparing toast is removed").
- Manual run on the phone: the preparing toast is too brief to capture at 21x21; it is covered by the integration test and widget tests.
