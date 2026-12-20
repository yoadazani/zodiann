# ZOD-UI-015: Visual Regression Harness (Golden Tests, Dark/Light × EN/HE) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (sequential, native; see Decision D14). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One shared golden-image harness that renders every public `shared_ui` component in all four combinations (dark/light × EN/HE), compares each against a committed golden on Windows, refuses silent golden updates, and fails the build when a new public component has no golden.

**Architecture:** A test-only helper in `packages/shared_ui/test/support/` renders a `GoldenSpec` (a component and its cases) under a combination and compares the captured image with `matchesGoldenFile` through a guarded comparator (exact match; an update is refused unless a reason is given). Specs live in `test/goldens/specs/`, one file per component family, and one runner iterates them. A coverage guard scans the library source and fails for any public widget that is neither covered nor excluded with a reason. A pure-Dart manifest of PNG hashes (checked in the `Core` job) makes a hand-edited PNG fail CI; `tool/goldens/update.dart` is the only sanctioned way to regenerate or adopt goldens and logs each regeneration that changes a golden.

**Tech Stack:** Flutter 3.50.0 (FVM), `flutter_test` (`matchesGoldenFile`, `LocalFileComparator`), `material_ui`, `crypto` (already a root and `shared_ui` dev dependency), Dart scripts under `tool/`.

**Spec:** `docs/development/shared-ui-design-system/ZOD-UI-015-build-the-automated-light-dark-en-he-visual-regression-harness.md`; `assets/zodiann-specification.md` L-19 (line 597), T-UI series; `docs/ci.md` section 6 (Windows `Full suite`) and section 2 (required checks). **Scope note:** L-19 reads "the layout in Hebrew and English on phone and tablet screens". This task builds the harness and covers components only; phone and tablet screen layouts belong to the screen tasks and the T-UI suite that will use this harness, so this task does not by itself satisfy L-19.

## Global Constraints

- Branch `task/ZOD-UI-015-visual-regression-harness`, from `main` @ `73b5fb6`. Never commit to `main`; no force-push, no `--no-verify`.
- Sequential in this session; no subagent implementation.
- Run tests one package at a time with the pinned SDK by path (the `fvm` launcher swallows exit codes): `/c/Users/user/fvm/versions/3.50.0/bin/flutter` and `.../bin/dart` from the shell. Below, `flutter` and `dart` mean those binaries; the update tool's `--flutter` takes the `.bat` form (D8). After an interrupted run, rerun only what did not run.
- Goldens are generated and compared on **Windows only** (`docs/ci.md` section 6: `Full suite` runs on `windows-latest`; `Core` and `Lint` on Ubuntu run no Flutter test). The comparator is exact (no tolerance). A CI mismatch with local goldens follows Risk R1, not a silent tolerance.
- The existing sheet tests, their support files and the design-reference PNGs are not edited (goldens complement them). New code only imports `load_bundled_fonts.dart` from the existing support files.
- Public repo: no device identifiers anywhere. No device is used in this task.
- No approval history in docs: `UPDATES.md` records what changed and why (the design change), not who approved.
- Hebrew copy: labels come from existing ARB keys or the Hebrew entity names (`entity_names.dart`) where one fits; any other fixture text lives in one test-only file (`golden_copy.dart`), never product copy.
- `tool/goldens/golden_manifest.dart` imports only `dart:io`, `dart:convert` and `package:crypto`: no Flutter, no `package:test`, so `dart test test/architecture` stays pure Dart (precedent: `test/architecture/launcher_icons_test.dart` imports `tool/` code).

## Decisions

- **D1 (exact comparison):** the comparator keeps Flutter's pixel-exact comparison (`compare` throws `FlutterError` on any difference and on a missing golden). Fonts are bundled, so text rasterisation is deterministic on one OS.
- **D2 (rendering):** device pixel ratio 1, each case in a fixed-size cell on the theme's `bg`, `Material` ancestor, bundled fonts loaded, one `RepaintBoundary` captured with `tester.runAsync` + `RepaintBoundary.toImage` (as `test/support/icon_capture.dart` does) and compared with `expectLater(imageFuture, matchesGoldenFile(key))`. Hebrew: `Directionality.rtl` and `withZodiannScript(..., ZodiannScript.hebrew)`, as `button_harness.dart` does. Images that a case needs (the logo) are decoded under `runAsync` before capture.
- **D3 (combinations):** `GoldenCombo` has exactly four values: `dark-en`, `dark-he`, `light-en`, `light-he`. File name: `images/<Component>/<case>.<combo>.png`, where `<Component>` is `GoldenSpec.component`.
- **D4 (cases per component):** every spec has a `states` case (a static sheet of the component's variants and sizes plus disabled and selected/checked forms where it has them) and, for a focusable component, a `focus` case (keyboard focus ring on the first focusable control). **Hover and pressed are not golden-tested**: they need a held pointer, and the existing sheet tests already cover them in dark and light. Recorded in `docs/ui-goldens.md` as a known limit.
- **D5 (scope):** every public widget class exported from `lib/shared_ui.dart` under `lib/src/widgets/` and `lib/src/icons/`: 25 classes, which include the UI-004 to UI-014 components, the drawer, top bar, logo, play button, icon button, `ZodiannIcon` and `ZodiannDirectionalIcon`. `feature_wheel` and `feature_square` screens and canvases are out of scope (own fidelity tests; the helper is `shared_ui` test support and is not exported).
- **D6 (exclusions):** the mechanism stays (a map from class name to a reason of at least 20 characters, checked for honesty), but the map is **empty**: `ZodiannPanelHead`, `ZodiannTableHeader` and `ZodiannTableRow` are exported, so they are covered through their parents' `covers`. `ZodiannPressable` and other classes the library does not export are outside the guard by construction. Non-widget classes (controllers, specs, painters, data) need no entry. `showZodiannDialog` and `showZodiannDrawer` are functions; the widgets they present are covered. The exclusion tests use a synthetic fixture, not the real map.
- **D7 (layout):** goldens in `packages/shared_ui/test/goldens/images/`, the manifest `packages/shared_ui/test/goldens/MANIFEST.sha256` (sorted `<sha256>␣␣<relative path>` lines), the log `packages/shared_ui/test/goldens/UPDATES.md`, Flutter's failure output in `packages/shared_ui/test/goldens/failures/` (beside the runner). `.gitattributes` gets `packages/shared_ui/test/goldens/images/** binary` so every OS hashes identical bytes.
- **D8 (update workflow):** `flutter test --update-goldens` alone is refused by the comparator. The only route is `dart run tool/goldens/update.dart --reason "<why>" [--only <Component>]`, which refuses a missing reason or a non-Windows host, runs the update, rewrites the manifest and appends a dated entry (reason, files added, changed, removed) to `UPDATES.md`. It uses `.fvm/flutter_sdk/bin/flutter.bat` on Windows when present and falls back to `flutter` on `PATH` only when `.fvm/flutter_sdk` is absent (`--flutter <path>` overrides, which is how the executor passes the pinned binary). The reason travels in the child process's environment only. The child's exit code is propagated; if it is non-zero, the manifest and the log are not touched. `--flutter` must name an executable; on Windows that is `flutter.bat` (the `bin/flutter` shell script cannot be launched by `Process.start`; precedent: `flutterExecutable` in `tool/l10n_snapshot.dart`). When the diff is empty the tool prints `no change`, leaves the manifest and the log byte-identical and returns 0. A second mode, `--adopt <dir> --reason "<why>"`, takes a downloaded `golden-failures` artifact and maps `<dir>/<Component>/<case>.<combo>_testImage.png` to `images/<Component>/<case>.<combo>.png`: it copies only onto a golden that already exists, runs no Flutter child, may run on any host (it only copies bytes), then rewrites the manifest and appends a log entry marked `adopt`. Any file in `<dir>` that is not a `_testImage.png` of an existing golden, an empty or unmatched directory, or a missing reason is a usage error (exit 64) and nothing is touched. A PNG edited without the tool fails the manifest check in `Core`. `--only` matches `"<Component> "` (trailing space) with `--plain-name`, so `ZodiannToast` does not select `ZodiannToastHost`.
- **D9 (non-Windows hosts):** goldens skip with a printed reason on a non-Windows host, **except** when the `CI` environment variable is set, where `defineGoldenSpec` throws, so a runner change cannot silently skip them.
- **D10 (CI):** no new job and no new required check: `Full suite` is already required for every PR into `main` and runs `flutter test` in `shared_ui`. One step is added to the `full` job, **after `Full test suite`**: `actions/upload-artifact` (same pinned SHA as the existing `ci-timing-full` step), name `golden-failures`, path `packages/shared_ui/test/goldens/failures`, `if: always()` and `if-no-files-found: ignore` (`test/architecture/ci_workflow_test.dart` allows only `if: always()`, forbids it on timed steps and forbids `continue-on-error`; the new step satisfies all three and that test is not edited). The comparator overrides `getFailureFile` so each failure image is written to `failures/<Component>/<case>.<combo>_<kind>.png` (Flutter's default names a file by the last path segment only, so every component's `states.dark-en` would overwrite the others). `<kind>` is Flutter's `masterImage`, `testImage`, `isolatedDiff` or `maskedDiff`; `_testImage.png` is the render made on the runner.
- **D11 (determinism):** frames are advanced by fixed `pump(Duration)` calls, never `pumpAndSettle` on an animation that may not settle. The real flaky sources are: a focused text field's blinking caret, the animated switch, segmented control, radio and body chip after a state change, and the drawer and dialog route barriers. The focus case pumps zero duration after `requestFocus` so the caret is in one fixed state.
- **D12 (size and time):** goldens are cropped to their cell (about 132 PNGs). Budgets to report, not enforce: PNG total and the added `Full suite` time. If the PNGs exceed 8 MB or the added time exceeds 60 s, stop and ask.
- **D13 (the guard's discovery):** run on comment-stripped source text, across whitespace and newlines (the formatter splits headers and exports). A class is a public widget when its name does not start with `_` and the header matches `class\s+(\w+)(<[^>]*>)?\s+extends\s+(StatelessWidget|StatefulWidget)\b`, or the header names `PreferredSizeWidget` after `implements`. Export clauses in `lib/shared_ui.dart` are parsed with `export\s+'[^']+'\s*(show|hide)\s+[^;]+;` (and plain `export`), so `show` limits and `hide` removes classes. Only files named by an export clause contribute: a plain export contributes every public widget of that file, `show` limits it and `hide` removes names (so the public `ZodiannPressable`, which `lib/shared_ui.dart` does not export, is outside the guard by construction). Known limits, recorded in `docs/ui-goldens.md`: a widget that extends a custom base class instead of `StatelessWidget` or `StatefulWidget` is not discovered, and re-exports made through other files (the button file's `show ZodiannFocusRingPainter`) are not followed.
- **D14 (execution):** sequential. The family tasks share the harness interface and add files to the same registry; there is no independent work to split.

## Risks

- **R1:** `windows-latest` may rasterise differently from the owner's Windows 11 (CPU-dependent antialiasing or blur). Mitigation: Task 8 proves the goldens on a real CI run before the PR is presented as ready. **Fallback if the CI render differs:** download the `golden-failures` artifact, run `dart run tool/goldens/update.dart --adopt <dir> --reason "adopt the windows-latest render"`, commit goldens, manifest and log, and push; no tolerance is introduced. This fallback and who generates the goldens are open item O1 below.
- **R2:** repository size (about 132 PNGs). Mitigation: cropped cells, D12.
- **R3:** `Full suite`'s timed step is already near its 240 s warning (docs/ci.md). Mitigation: D12 measurement; split the runner by family if needed (the guard reads the aggregated list and is unaffected).
- **R4:** `ci_workflow_test.dart` and the Gate 1 guard pin the workflow. Mitigation: D10 conforms to them; Task 7 runs `dart test test/architecture` after the edit.

## Review Focus

1. **Flaky frames** (caret, animated switch/segmented/radio/chip, route barriers): the same case rendered twice must give identical bytes. Pinned by `golden_determinism_test.dart` (Task 2).
2. **Overflow or clipping in Hebrew/RTL**: an overflow fails the case; a test renders a long Hebrew label in a narrow cell and expects the failure. Pinned in Task 2.
3. **A harness that does not apply the theme or language, compares the wrong golden, or draws nothing** (four identical images, or a blank cell, for example the logo asset not loaded): harness tests assert the captured bytes differ across combinations and between `focus` and `states`; the guard asserts dark ≠ light for every case, en ≠ he unless `languageNeutral`, and no golden is a single colour. Pinned in Tasks 2 and 3.
4. **A silent skip or silent rewrite** (non-Windows run, or `--update-goldens` rewriting everything): D9 and D8. Pinned in Tasks 1 and 2.
5. **Orphan, renamed or hand-edited goldens and a stale manifest; a failure artifact that overwrites itself**: the manifest check (`Core`), the guard's orphan check, and the `getFailureFile` test. Pinned in Tasks 1 and 3.

## File Structure

| Path | Responsibility |
|---|---|
| `tool/goldens/golden_manifest.dart` | pure Dart: hash a directory of PNGs, parse and render the manifest, diff two manifests, format an `UPDATES.md` entry |
| `tool/goldens/update.dart` | the update and adopt commands (D8); exports `parseUpdateArgs` and `runUpdate` for tests |
| `test/architecture/golden_manifest_test.dart` | root, pure Dart: manifest equals the PNG bytes; tool functions behave (runs in `Core`) |
| `packages/shared_ui/test/support/golden_comparator.dart` | `ZodiannGoldenComparator` (exact; update gated; per-component failure files) |
| `packages/shared_ui/test/support/golden_harness.dart` | `GoldenCombo`, `GoldenCase`, `GoldenSpec`, `GoldenCopy`, `renderGoldenImage`, `defineGoldenSpec` |
| `packages/shared_ui/test/support/golden_copy.dart` | test-only EN/HE fixture text |
| `packages/shared_ui/test/goldens/specs/{actions,inputs,display,overlays,navigation}_specs.dart` | the specs by family |
| `packages/shared_ui/test/goldens/specs/{all_specs,exclusions}.dart` | the aggregated list; the (empty) exclusion map |
| `packages/shared_ui/test/goldens/component_goldens_test.dart` | the runner: one test per spec × case × combo |
| `packages/shared_ui/test/goldens/golden_harness_test.dart`, `golden_determinism_test.dart` | harness self-tests |
| `packages/shared_ui/test/goldens/golden_coverage_guard_test.dart` | the coverage guard |
| `packages/shared_ui/test/goldens/images/**`, `MANIFEST.sha256`, `UPDATES.md` | the goldens, their manifest, the log |
| `docs/ui-goldens.md`; `docs/ci.md`; `.github/workflows/ci.yml`; `.gitignore`; `.gitattributes` | workflow doc; CI notes; failure upload; ignore the failure folder; binary goldens |

---

### Task 1: Manifest tooling, the update tool and the guarded comparator

**Files:**
- Create: `tool/goldens/golden_manifest.dart`, `tool/goldens/update.dart`, `test/architecture/golden_manifest_test.dart`, `packages/shared_ui/test/support/golden_comparator.dart`, `packages/shared_ui/test/goldens/golden_harness_test.dart` (comparator group only here)
- Modify: `.gitattributes`, `.gitignore`. No `pubspec.yaml` change (`crypto` is already a root dev dependency).

**Interfaces:**
- Produces (`golden_manifest.dart`): `Map<String, String> hashImages(Directory images)` (relative posix path to lowercase sha256, `.png` only, sorted); `String renderManifest(Map<String, String>)`; `Map<String, String> parseManifest(String)` (throws `FormatException` on a malformed or unsorted line); `({List<String> added, List<String> changed, List<String> removed}) diffManifests(Map<String, String> before, Map<String, String> after)`; `String formatUpdateEntry({required DateTime date, required String reason, required ({List<String> added, List<String> changed, List<String> removed}) diff})`.
- Produces (`update.dart`): `UpdateArgs parseUpdateArgs(List<String> args, {required bool isWindows})` (fields `reason`, `only`, `flutter`, `adoptDir`; throws `UsageError` on a blank reason or a non-Windows host); `List<String> flutterTestArguments(UpdateArgs)` (`[test, --update-goldens, test/goldens/component_goldens_test.dart]` plus `--plain-name, "<Component> "` with `--only`); `Future<int> runUpdate(UpdateArgs, {Future<int> Function(List<String> command, Map<String, String> env, String workingDirectory)? runProcess})` (exit 0 on success, 64 on usage error, the child's code otherwise; the manifest and log are written only when the child exits 0).
- Produces (`golden_comparator.dart`): `class ZodiannGoldenComparator extends LocalFileComparator`, constructor `(Uri testFile, {Map<String, String>? environment})`. `compare` is Flutter's (throws `FlutterError` on a pixel difference, `fail` on a missing golden). `update` throws `StateError` naming `tool/goldens/update.dart` unless `ZODIANN_GOLDEN_UPDATE_REASON` is non-empty in `environment` (default `Platform.environment`). `getFailureFile(String failure, Uri golden, Uri basedir)` returns `<basedir>/failures/<Component>/<case-with-combo>_<failure>.png`, taking `<Component>` from the golden path's parent directory name.

- [ ] **Step 1: Write the failing tests.**
  - `golden_manifest_test.dart` (root): `hashImages` of a temp directory with two PNG-named files and one `.txt` returns exactly the two, sorted, with the known sha256 of their bytes; `renderManifest`/`parseManifest` round-trip; `parseManifest` rejects an unsorted manifest and a short hash; `diffManifests` reports one added, one changed, one removed; `formatUpdateEntry` contains the ISO date, the reason and every path; `parseUpdateArgs` rejects a missing reason, a blank reason and `isWindows: false`, and accepts `--only ZodiannBanner`; `flutterTestArguments` with and without `--only`; `runUpdate` with an injected `runProcess` returning 1 leaves a temp manifest and log untouched and returns 1, returning 0 with a changed image rewrites both and returns 0, returning 0 with an unchanged image directory leaves the log byte-identical (`no change`), and the reason is in the injected environment and not in the command line; `--adopt` with a temp images directory and a temp artifact directory: (1) one `<Component>/<case>.<combo>_testImage.png` over an existing golden is copied, the manifest is rewritten and the log gains an `adopt` entry; (2) an unknown file exits 64 and leaves images, manifest and log untouched; (3) an empty directory exits 64; (4) a missing reason exits 64. The repo check: `hashImages(packages/shared_ui/test/goldens/images)` equals `parseManifest(MANIFEST.sha256)` (a missing directory or manifest is an empty map, so it passes before any golden exists).
  - `golden_harness_test.dart`, group `comparator` (plain `test(...)`, not `testWidgets`, because image decoding needs real async; the 4 × 4 PNGs are built with `dart:ui`; a temp directory holds the golden; the comparator's test-file URI is inside it, so failure files stay out of the repo): identical bytes → `compare` returns true; a 4 × 4 PNG differing in one pixel → `await expectLater(comparator.compare(bytes, uri), throwsA(isA<FlutterError>()))`; a missing golden → throws; `update` with an empty environment throws a `StateError` naming `tool/goldens/update.dart`; with the reason set it writes the bytes; after a failed compare of `images/ZodiannBanner/states.dark-en.png` and another of `images/ZodiannTag/states.dark-en.png`, the files `failures/ZodiannBanner/states.dark-en_testImage.png` and `failures/ZodiannTag/states.dark-en_testImage.png` both exist.
- [ ] **Step 2:** run `dart test test/architecture/golden_manifest_test.dart` (root) and `flutter test test/goldens/golden_harness_test.dart` (in `packages/shared_ui`). Expected: FAIL, files not found.
- [ ] **Step 3:** implement the three files to the interfaces above. Manifest line format `<sha256>␣␣<path>`, `\n` endings, trailing newline, sorted by path. Add `packages/shared_ui/test/goldens/images/** binary` to `.gitattributes` and `packages/shared_ui/test/goldens/failures/` to `.gitignore`.
- [ ] **Step 4:** rerun both. Expected: PASS.
- [ ] **Step 5:** `dart analyze` and `dart format --set-exit-if-changed` on the new files exit 0; commit `test(ZOD-UI-015): add the golden update tool, manifest tooling and guarded comparator`.

### Task 2: The harness, proved on one component

**Files:**
- Create: `packages/shared_ui/test/support/golden_harness.dart`, `golden_copy.dart`, `packages/shared_ui/test/goldens/specs/display_specs.dart` (Banner only for now), `specs/all_specs.dart`, `component_goldens_test.dart`, `golden_determinism_test.dart`; extend `golden_harness_test.dart`
- Generate: the Banner goldens, through the tool

**Interfaces:**
- Produces: `enum GoldenCombo { darkEn, darkHe, lightEn, lightHe }` with `String get name` (`dark-en` …), `ThemeData get theme`, `bool get hebrew`.
- `typedef GoldenBuilder = Widget Function(GoldenCombo combo, GoldenCopy copy)`.
- `class GoldenCase { const GoldenCase({required String id, required GoldenBuilder build, Size size = const Size(360, 200), bool focusFirst = false, bool languageNeutral = false, Duration pump = const Duration(milliseconds: 400)}); }`
- `class GoldenSpec { const GoldenSpec({required String component, required List<String> covers, required List<GoldenCase> cases}); }` where `covers` are the widget class names the cases must build (generic suffixes dropped).
- `Future<ui.Image> renderGoldenImage(WidgetTester tester, GoldenSpec spec, GoldenCase c, GoldenCombo combo)` and `Future<Uint8List> renderGoldenBytes(...)` (PNG bytes of the same render).
- `void defineGoldenSpec(GoldenSpec spec, {bool? isWindows, Map<String, String>? environment})`: registers one `testWidgets` per case × combo named `<Component> <case> <combo>`, installs `ZodiannGoldenComparator(Uri.file('${Directory.current.path}/test/goldens/component_goldens_test.dart'))` in `setUpAll` and restores the previous `goldenFileComparator` in `tearDownAll`, and compares with `expectLater(renderGoldenImage(...), matchesGoldenFile('images/<Component>/<case>.<combo>.png'))`.
- `class GoldenCopy { String pick(String en, String he); }`; fixtures in `golden_copy.dart`.
- `final List<GoldenSpec> allGoldenSpecs`.
- Behaviour fixed by D2, D9, D11, plus: after pumping, every `covers` class is found in the tree (match on `runtimeType.toString()` up to the first `<`); the focus case calls `requestFocus` on the first focusable with traditional highlight mode and pumps zero duration.

- [ ] **Step 1: Write the failing tests.**
  - `golden_harness_test.dart`, group `harness`: `GoldenCombo` has exactly four values with the four names; a spec whose `covers` names a class its case does not build fails with a message naming the class; with `isWindows: false` and an empty environment the generated tests are skipped with a reason, and with `{'CI': 'true'}` `defineGoldenSpec` throws; a long Hebrew label in a 60 px cell makes the render fail with the overflow; a spec registered without PNGs fails with "Could not be compared against non-existent file" (the RED the family tasks rely on); for one spec with a `states` and a `focus` case, `renderGoldenBytes` of the four combinations are pairwise different, and the `focus` bytes differ from the `states` bytes (these catch a harness that ignores the combination or compares the wrong golden).
  - `golden_determinism_test.dart`: render each of these twice in one process and expect identical bytes: a focused `ZodiannTextField` in `dark-he`; a `ZodiannSwitch` after its `value` toggles; a `ZodiannSegmentedControl` after a selection change; a dialog and the drawer presented through `showZodiannDialog` / `showZodiannDrawer`. Each uses a throwaway spec defined inside the test file (not in `allGoldenSpecs`).
- [ ] **Step 2:** run both files. Expected: FAIL (missing harness).
- [ ] **Step 3:** implement the harness and the Banner spec (`neutral`, `danger` variants in one `states` case; `covers: ['ZodiannBanner']`).
- [ ] **Step 4:** run the harness and determinism files. Expected: PASS. If a determinism case fails, fix the pumping in the harness, never the test.
- [ ] **Step 5:** run the runner with no goldens: expected FAIL with the non-existent-file message (4 tests). Generate with `--only ZodiannBanner` first: `dart run tool/goldens/update.dart --flutter C:/Users/user/fvm/versions/3.50.0/bin/flutter.bat --only ZodiannBanner --reason "ZOD-UI-015 banner goldens"`, and confirm exactly 4 tests were selected (the trailing-space `--plain-name` survives the `.bat`). Rerun the runner without the flag: 4 tests pass, `images/ZodiannBanner/` holds 4 PNGs, `MANIFEST.sha256` has 4 lines and `UPDATES.md` has one entry. Open each of the four PNGs (Read tool): dark differs from light, Hebrew is right-to-left with Hebrew glyphs, nothing is clipped. Run the tool a second time with `--reason "no change check"`: it reports no change and appends nothing.
- [ ] **Step 6:** `dart test test/architecture/golden_manifest_test.dart` passes with the real manifest; commit `test(ZOD-UI-015): add the golden harness and the banner goldens`.

### Task 3: The coverage guard (written first, RED until the families land)

**Files:**
- Create: `packages/shared_ui/test/goldens/golden_coverage_guard_test.dart`, `packages/shared_ui/test/goldens/specs/exclusions.dart`

**Interfaces:**
- Produces: `const Map<String, String> goldenExclusions = {}` (class name to reason, D6); in the test file, `Set<String> discoverPublicWidgets(String source)`, `Set<String> exportedNames(String exportsSource, Map<String, Set<String>> declaredByFile)` (keys are the paths as written in the export clauses, for example `src/widgets/zodiann_banner.dart`) and `List<String> coverageProblems({required Set<String> discovered, required Set<String> covered, required Map<String, String> exclusions})`.
- Consumes: `allGoldenSpecs`, `GoldenCombo`.

- [ ] **Step 1: Write the guard tests** (run from the package root, reading `lib/` as text):
  - `discovery` unit tests on snippets: a `StatelessWidget`; a `StatefulWidget` with a generic header `class ZodiannRadioList<T> extends StatefulWidget`; a header split across lines (`class ZodiannPanel\n    extends StatelessWidget`); `extends StatelessWidget implements PreferredSizeWidget`; a commented-out class; a private `_Foo extends StatelessWidget`; a `final class Bar extends ChangeNotifier` — only the public widgets are returned. `exportedNames` on a plain export, a multi-line `show` that limits the result, a `hide`, and a file that declares a widget but has no export clause (absent from the result).
  - `coverageProblems` unit tests with synthetic data: an uncovered class is reported by name with the instruction to add a spec (`docs/ui-goldens.md`); an exclusion that names an undiscovered class, has a reason under 20 characters, or is also covered is reported; a covered name that is not a public widget is reported; a clean input reports nothing.
  - On the repository: the discovered set (from `lib/src/widgets` and `lib/src/icons`, filtered by `lib/shared_ui.dart`) has 25 classes; `coverageProblems(...)` over it with `allGoldenSpecs` and `goldenExclusions` is empty.
  - Goldens on disk: every spec × case × combo has its PNG, and no PNG under `images/` is outside that set; for each case dark ≠ light by bytes, en ≠ he unless the case is `languageNeutral`, and each PNG decodes to more than one distinct colour.
- [ ] **Step 2:** run it. Expected: the unit tests pass; the repository coverage test FAILS listing the 24 classes other than `ZodiannBanner` (the RED the family tasks turn green).
- [ ] **Step 3:** add `exclusions.dart` (empty map). Expected: the same single failing test.
- [ ] **Step 4:** commit `test(ZOD-UI-015): add the golden coverage guard` (the package is red locally on that one test until Task 6; nothing is pushed before Task 6).

### Tasks 4 to 6: The component families

**Family steps F1 to F5** (every family task runs exactly these):
- **F1:** write the family's specs file from the table below and register it in `all_specs.dart`. Fixtures follow the Hebrew-copy constraint; `covers` lists every class named in the table row.
- **F2:** run `flutter test test/goldens/component_goldens_test.dart` before any golden exists. Expected: the new cases FAIL with the non-existent-file message; the guard's missing list is unchanged.
- **F3:** generate with `dart run tool/goldens/update.dart --flutter C:/Users/user/fvm/versions/3.50.0/bin/flutter.bat --reason "ZOD-UI-015 <family> goldens" --only <Component>` for each new component (or without `--only` for the family). One `UPDATES.md` entry per run.
- **F4:** open every new PNG with the Read tool and confirm: the four combinations differ as expected, Hebrew is mirrored where the component mirrors, nothing is clipped, the focus ring is visible in each `focus` case, the logo and icons are not blank.
- **F5:** run the runner, `golden_coverage_guard_test.dart` and the root manifest test. Expected: the runner passes; the guard's missing list has shrunk by exactly the classes in the task's delta; the manifest test passes. Commit.

**Per-component cases** (`states` always; F = also a `focus` case):

| Task | Component spec | `covers` | `states` shows | F |
|---|---|---|---|---|
| 4 `actions_specs.dart` | `ZodiannButton` | `ZodiannButton` | 5 variants plus `dangerSolid` × regular and small, with and without icon, one disabled row | F |
| | `ZodiannIconButton` | `ZodiannIconButton` | `plain` and `boxed`, enabled and disabled | F |
| | `ZodiannPlayButton` | `ZodiannPlayButton` | play and pause, enabled and disabled | F |
| 5 `inputs_specs.dart` | `ZodiannTextField` | `ZodiannTextField` | empty, filled, error, disabled | F |
| | `ZodiannSelectField` | `ZodiannSelectField` | closed with value, closed empty, disabled | F |
| | `ZodiannSegmentedControl` | `ZodiannSegmentedControl` | 3 segments, each selection state, disabled | F |
| | `ZodiannSwitch` | `ZodiannSwitch` | on, off, disabled both (`languageNeutral`) | F |
| | `ZodiannOrbStepper` | `ZodiannOrbStepper` | mid value, at minimum, at maximum | F |
| | `ZodiannRadioList` | `ZodiannRadioList` | selected, unselected, disabled option | F |
| 6 `display_specs.dart` (adds to Banner), `overlays_specs.dart`, `navigation_specs.dart` | `ZodiannTag` | `ZodiannTag` | all 8 variants | |
| | `ZodiannBodyChip` | `ZodiannBodyChip` | on, off | |
| | `ZodiannPanel` | `ZodiannPanel`, `ZodiannPanelHead` | panel with head and body | |
| | `ZodiannTable` | `ZodiannTable`, `ZodiannTableHeader`, `ZodiannTableRow` | header, plain, selected and disabled rows, both densities | |
| | `ZodiannLogo` | `ZodiannLogo` | the logo as drawn in the combination's theme (the asset differs by theme; `languageNeutral`); decoded under `runAsync` | |
| | `ZodiannIcon` | `ZodiannIcon`, `ZodiannDirectionalIcon` | all 33 icons in a grid, plus `iconBack` and `iconFwd` (they mirror in RTL, so en ≠ he holds) | |
| | `ZodiannToast` | `ZodiannToast` | the four kinds (`progress` with a fixed value) | |
| | `ZodiannToastHost` | `ZodiannToastHost` | the host showing one toast shown through the controller | |
| | `ZodiannDialog` | `ZodiannDialog` | on a scrim, with its two buttons | F |
| | `ZodiannDrawer` | `ZodiannDrawer` | phone width, with groups and an active item | F |
| | `ZodiannTopBar` | `ZodiannTopBar` | with actions | F |

- [ ] **Task 4:** F1 to F5 for the actions family. Guard delta: `ZodiannButton`, `ZodiannIconButton`, `ZodiannPlayButton`. Commit `test(ZOD-UI-015): golden coverage for the buttons`.
- [ ] **Task 5:** F1 to F5 for the inputs family. Delta: `ZodiannTextField`, `ZodiannSelectField`, `ZodiannSegmentedControl`, `ZodiannSwitch`, `ZodiannOrbStepper`, `ZodiannRadioList`. Commit `test(ZOD-UI-015): golden coverage for the inputs`.
- [ ] **Task 6:** F1 to F5 for the display, overlay and navigation families. Delta: `ZodiannTag`, `ZodiannBodyChip`, `ZodiannPanel`, `ZodiannPanelHead`, `ZodiannTable`, `ZodiannTableHeader`, `ZodiannTableRow`, `ZodiannLogo`, `ZodiannIcon`, `ZodiannDirectionalIcon`, `ZodiannToast`, `ZodiannToastHost`, `ZodiannDialog`, `ZodiannDrawer`, `ZodiannTopBar`. At the end the whole guard is green: run `flutter test test/goldens` (all pass); record the test count, the PNG count (132 expected: 21 specs plus 12 focus cases, times 4) and the total size (D12). Commit `test(ZOD-UI-015): golden coverage for display, overlays and navigation`.

### Task 7: Documentation and the CI step

**Files:**
- Create: `docs/ui-goldens.md`
- Modify: `docs/ci.md`, `.github/workflows/ci.yml`

- [ ] **Step 1:** add the `golden-failures` upload step to the `full` job after `Full test suite` exactly as D10 specifies. Run `dart test test/architecture` at the root. Expected: PASS with `ci_workflow_test.dart` and the Gate 1 guard unedited.
- [ ] **Step 2:** write `docs/ui-goldens.md`: what is compared and why Windows only; the four combinations; how to add a component (spec file, `covers`, the guard's message, the exclusion rule); how to update deliberately (the tool, review every changed PNG with the Read tool, commit PNGs, manifest and log together); the `--adopt` route for a CI render (the artifact's `*_testImage.png` is what `windows-latest` drew); the known limits (D4 hover and pressed, D13 custom base classes, feature screens, non-Windows hosts); how a CI failure is read. Add to `docs/ci.md` a section pointing to it, the new step, and the sentence that `ci_workflow_test.dart` passes unchanged; update its description of what that test pins.
- [ ] **Step 3:** `dart format`, `dart analyze` on the changed files exit 0; commit `docs(ZOD-UI-015): document the golden workflow and upload the failure images`.

### Task 8: Verification, proofs and records

**Files:**
- Modify: the task file's status and notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` (Completed Tasks, Current Task, Next Recommended Task, Technical Decisions, Verification, Git State)

- [ ] **Step 1: Existing tests unchanged.** `git diff --stat main -- packages/shared_ui/test/widgets packages/shared_ui/test/support/button_harness.dart packages/shared_ui/test/fonts design-reference test/architecture/ci_workflow_test.dart` shows nothing; the new files only add.
- [ ] **Step 2: Full local runs**, each package alone: `flutter test` in `packages/shared_ui` (all pass; count recorded; added time against the previous full run, D12), `dart test test/architecture` at the root, `dart run melos run lint` exit 0 (read the exit code of the pinned `dart`).
- [ ] **Step 3: Criterion 1, local mutation proof.** Scratch edit (uncommitted): add 1 px to a padding in `zodiann_banner.dart`; `flutter test test/goldens/component_goldens_test.dart` fails the Banner cases in all four combinations and writes `failures/ZodiannBanner/states.<combo>_testImage.png` (and the other kinds); revert with `git checkout -- <file>`; `git status` shows no scratch change. Second mutation: change one dark token value; the dark cases of an affected component fail and its light cases pass.
- [ ] **Step 4: Update-workflow proof.** `flutter test --update-goldens` without the reason is refused (message names the tool); a hand-edited PNG (flip one byte, uncommitted) fails `dart test test/architecture/golden_manifest_test.dart`; restore it.
- [ ] **Step 5: Criterion 2.** The guard is green; record the discovered count (25), covered count (25) and exclusion count (0). Add a throwaway `class ZodiannScratch extends StatelessWidget` to `lib/src/widgets/` with an export line: the guard fails naming it; remove both.
- [ ] **Step 6: CI proof (the owner is asked before the throwaway branch is pushed).** Push the task branch and open the PR into `main`; wait for `Full suite` on `windows-latest`: every golden test must pass against the locally generated goldens (R1). Then push a throwaway branch from the task head with the one-pixel Banner edit, open a draft PR, confirm `Full suite` fails and `golden-failures` is uploaded with `failures/ZodiannBanner/...`, and close the draft unmerged. Record the run links. If the first run differs from the local goldens, apply the R1 fallback only after reporting to the owner.
- [ ] **Step 7: Independent review** of the whole branch by a fresh reviewer (`requesting-code-review`); resolve Important findings test-first.
- [ ] **Step 8: Records**, only after the above: tick the task's two acceptance criteria with the evidence, set the status Done (the task's "ongoing" note stays: a new component adds a spec), update `TASKS.md`. In `PROGRESS.md` add a Technical Decisions row that supersedes the ZOD-UI-001 decision of "no committed goldens (platform font rendering)": goldens are committed, Windows-only, exact, with the update workflow (D8); record the verification evidence naming commands, results and the code head. Commit `docs(ZOD-UI-015): record verification`, push, then `docs(ZOD-UI-015): record PR link`.

## Open items for the owner

- **O1: who generates the committed goldens, and the R1 fallback.** Recommended: render them locally on the owner's Windows 11 (the plan above), prove them on the `windows-latest` run, and, only if that run differs, adopt the runner's renders through the logged `--adopt` step (R1). Alternatives: generate from CI from the start (extra round trips; always matches the required check), or accept a stated tolerance (loosens "a deliberate pixel change fails", not recommended).

## Plan review

### Round 1 (comprehensive, independent). Verdict: approve after corrections

| ID | Severity | Finding | Disposition |
|---|---|---|---|
| C1 | Critical | the `if: failure()` upload step breaks `ci_workflow_test.dart` (only `always()` allowed) | applied: D10, Task 7 use `if: always()` after `Full test suite`, `if-no-files-found: ignore`, no `continue-on-error` |
| C2 | Critical | failure images go to `test/goldens/failures`, named by last path segment only (components overwrite each other) | applied: path corrected in D7, D10; comparator overrides `getFailureFile` with a per-component folder; test in Task 1 |
| C3 | Critical | the comparator test expected `false`; Flutter throws `FlutterError` | applied: Task 1 tests use `throwsA(isA<FlutterError>())` and the identical-bytes positive case |
| I1 | Important | `ZodiannPressable` is not exported, so its exclusion would fail the honesty check | applied: dropped from D6; unexported classes are outside the guard by construction |
| I2 | Important | `ZodiannDirectionalIcon` missing from the plan | applied: D5 (25 classes), `ZodiannIcon` spec covers it, `iconBack`/`iconForward` in the grid |
| I3 | Important | cover `ZodiannPanelHead`, `ZodiannTableHeader`, `ZodiannTableRow` through `covers` instead of excluding | applied: D6 exclusion map is empty; mechanism tested with synthetic data |
| I4 | Important | discovery regex and export parsing must handle multi-line headers and exports | applied: D13 and Task 3 snippets (split header, generic header, multi-line `show`, comment) |
| I5 | Important | no indeterminate toast exists (progress is 0..1), so the determinism premise was wrong | applied: D11, Review Focus 1, Task 2 determinism cases use the caret, animated switch/segmented control and the route barriers |
| I6 | Important | goldens generated by hand before the tool existed; Task 8 wrote a misleading first log entry | applied: the update tool moved to Task 1; every generation uses it with a real reason; the delete-a-PNG trick removed |
| I7 | Important | the tool's Flutter binary and exit-code handling were unspecified | applied: D8 (default SDK path, `--flutter` override, reason in the child environment only, exit code propagated, no manifest or log write on failure); tested in Task 1 |
| I8 | Important | no test caught a wrong-combination golden; no missing-golden RED | applied: Task 2 harness tests (combinations pairwise different, `focus` differs from `states`, missing-golden failure); F2 in the family steps |
| I9 | Important | underspecified steps (F1 to F5, comparator URI, capture method, guard deltas) | applied: family steps F1 to F5 listed once, per-task guard deltas by class name, comparator URI and `setUpAll`/`tearDownAll` stated, capture method fixed in D2 |
| I10 | Important | R1 needed a pre-decided fallback | applied: R1 and D8 `--adopt <dir>` mode; the choice of who generates stays open item O1 |
| M1 | Minor | `crypto` is already a root dependency | applied: "no `pubspec.yaml` change" |
| M2 | Minor | `.gitattributes` for the PNGs | applied: D7, Task 1 |
| M3 | Minor | supersede the ZOD-UI-001 "no committed goldens" decision; update `docs/ci.md` | applied: Task 8 Step 8, Task 7 Step 2 |
| M4 | Minor | `--only` substring selects `ZodiannToastHost` for `ZodiannToast` | applied: D8 matches `"<Component> "` |
| M5 | Minor | logo asset differs by theme and needs decoding before capture | applied: D2 and the `ZodiannLogo` row |
| M6 | Minor | L-19 mentions screen layouts on phone and tablet | applied: Spec line scope note |
| M7 | Minor | the manifest tool must stay pure Dart | applied: Global Constraints |

**Needs user decision:** O1 above (not resolved by the planner).

### Round 2 (focused: the revision, the new surfaces and a consistency sweep). Verdict: approve after corrections

All 20 round-1 corrections confirmed applied. Counts re-derived: 25 classes, 21 specs, 33 cases, 132 PNGs, guard deltas 3 + 6 + 15 = 24 after Banner.

| ID | Severity | Finding | Disposition |
|---|---|---|---|
| I1 | Important | `exportedNames` took a flat set, so an unexported public widget (`ZodiannPressable`) would be counted (26 classes) | applied: the signature takes `declaredByFile`; only files named by an export contribute; tests for an unexported file and for `show`; D13 states the re-export limit |
| I2 | Important | `--flutter` pointed at the `flutter` shell script, which `Process.start` cannot launch on Windows | applied: every example uses `flutter.bat`; D8 says `--flutter` names an executable |
| I3 | Important | `--adopt` untested and its mapping unspecified | applied: D8 states the mapping, the existing-golden rule, no Flutter child, any host, exit 64 cases and the `adopt` log marker; four Task 1 tests |
| I4 | Important | the no-change behaviour was expected but not specified or tested | applied: D8 (`no change`, files byte-identical, exit 0); Task 1 test; Architecture sentence says "each regeneration that changes a golden" |
| M1 | Minor | `iconForward` does not exist | applied: `iconFwd` |
| M2 | Minor | comparator tests need real async | applied: plain `test(...)`, images built with `dart:ui` |
| M3 | Minor | `--only` with a trailing space goes through the `.bat` | applied: Task 2 Step 5 generates with `--only ZodiannBanner` first and checks 4 tests were selected |

No Critical finding, no new product decision. Two rounds are used; nothing is open except O1.
