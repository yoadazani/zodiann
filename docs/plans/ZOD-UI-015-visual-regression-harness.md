# ZOD-UI-015: Visual Regression Harness (Golden Tests, Dark/Light × EN/HE) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (sequential, native; see Decision D14). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One shared golden-image harness that renders every public `shared_ui` component in all four combinations (dark/light × EN/HE), compares each against a committed golden on Windows, refuses silent golden updates, and fails the build when a new public component has no golden.

**Architecture:** A test-only helper in `packages/shared_ui/test/support/` renders a `GoldenSpec` (a component and its cases) under a combination and compares it with `matchesGoldenFile` through a guarded comparator (exact match; an update is refused unless a reason is given). Specs live in `test/goldens/specs/`, one file per component family, and one runner iterates them. A coverage guard scans the library source and fails for any public widget that is neither covered nor excluded with a reason. A pure-Dart manifest of PNG hashes (checked in the `Core` job) makes a hand-edited PNG fail CI; `tool/goldens/update.dart` is the only sanctioned way to regenerate goldens and logs each regeneration.

**Tech Stack:** Flutter 3.50.0 (FVM), `flutter_test` (`matchesGoldenFile`, `LocalFileComparator`), `material_ui`, `crypto` (already in the workspace lock), Dart scripts under `tool/`.

**Spec:** `docs/development/shared-ui-design-system/ZOD-UI-015-build-the-automated-light-dark-en-he-visual-regression-harness.md`; `assets/zodiann-specification.md` L-19 (line 597), T-UI series; `docs/ci.md` section 6 (Windows `Full suite`) and section 2 (required checks).

## Global Constraints

- Branch `task/ZOD-UI-015-visual-regression-harness`, from `main` @ `73b5fb6`. Never commit to `main`; no force-push, no `--no-verify`.
- Sequential in this session; no subagent implementation.
- Run tests one package at a time with the pinned SDK by path (the `fvm` launcher swallows exit codes): `/c/Users/user/fvm/versions/3.50.0/bin/flutter` and `.../bin/dart`. Below, `flutter` and `dart` mean those binaries. After an interrupted run, rerun only what did not run.
- Goldens are generated and compared on **Windows only** (`docs/ci.md` section 6: `Full suite` runs on `windows-latest`; `Core` and `Lint` on Ubuntu run no Flutter test). No tolerance is added (the comparator is exact); a CI mismatch with local goldens is a stop-and-ask event (Risk R1), not a reason to widen it.
- The existing sheet tests, their support files and the design-reference PNGs are not edited (the task's non-goal "complement, not replace"). New code only imports `load_bundled_fonts.dart` from the existing support files.
- Public repo: no device identifiers anywhere. No device is used in this task.
- No approval history in docs: `UPDATES.md` records what changed and why (the design change), not who approved.
- Hebrew copy: component labels come from existing ARB keys or the Hebrew entity names (`entity_names.dart`) where one fits; any other fixture text lives in one test-only file (`golden_copy.dart`) and is never product copy.

## Decisions

- **D1 (exact comparison):** the comparator keeps Flutter's default tolerance of 0. Fonts are bundled, so text rasterisation is deterministic on one OS. Deviating is Risk R1.
- **D2 (rendering):** device pixel ratio 1, each case in a fixed-size cell on the theme's `bg`, `Material` ancestor, bundled fonts loaded, one `RepaintBoundary` captured. Hebrew: `Directionality.rtl` and `withZodiannScript(..., ZodiannScript.hebrew)`, as `button_harness.dart` does.
- **D3 (combinations):** `GoldenCombo` has exactly four values: `dark-en`, `dark-he`, `light-en`, `light-he`. File name: `<Component>/<case>.<combo>.png`.
- **D4 (cases per component):** every spec has a `states` case (a static sheet of the component's variants and sizes plus its disabled and selected/checked forms where it has them) and, for a focusable component, a `focus` case (keyboard focus ring on the first focusable control). **Hover and pressed are not golden-tested**: they need a held pointer, and the existing sheet tests already cover them for dark and light. Recorded in `docs/ui-goldens.md` as a known limit.
- **D5 (scope):** every public widget class exported from `lib/shared_ui.dart` under `lib/src/widgets/` and `lib/src/icons/`, which includes the UI-004 to UI-014 components, the drawer, top bar, logo, play button, icon button and `ZodiannIcon`. `feature_wheel` and `feature_square` screens and canvases are out of scope (they have their own fidelity tests; the helper is `shared_ui` test support and is not exported).
- **D6 (exclusions):** each exclusion has a reason string the guard requires. Planned: `ZodiannPressable` (base behaviour, drawn through every pressable component), `ZodiannTableHeader` and `ZodiannTableRow` (drawn by `ZodiannTable`), `ZodiannPanelHead` (drawn by `ZodiannPanel`). Non-widget classes (controllers, specs, painters, data) are not widgets and need no entry. `showZodiannDialog` and `showZodiannDrawer` are functions; the widgets they present are covered.
- **D7 (layout):** goldens in `packages/shared_ui/test/goldens/images/`, the manifest `packages/shared_ui/test/goldens/MANIFEST.sha256` (sorted `<sha256>  <relative path>` lines), the log `packages/shared_ui/test/goldens/UPDATES.md`.
- **D8 (update workflow):** `flutter test --update-goldens` alone is refused by the comparator. The only route is `dart run tool/goldens/update.dart --reason "<why>" [--only <Component>]`, which refuses a missing reason or a non-Windows host, runs the update, rewrites the manifest and appends a dated entry (reason, files added, changed, removed) to `UPDATES.md`. A PNG edited without the tool fails the manifest check in `Core`.
- **D9 (non-Windows hosts):** goldens skip with a printed reason on a non-Windows host, **except** when the `CI` environment variable is set, where they fail instead, so a runner change cannot silently skip them.
- **D10 (CI):** no new job and no new required check: `Full suite` is already required for every PR into `main` and runs `flutter test` in `shared_ui`, so a UI package change cannot merge with a golden mismatch. One step is added to the `full` job: upload the Flutter failure images on failure.
- **D11 (determinism):** frames are advanced by fixed `pump(Duration)` calls, never `pumpAndSettle` on animations that do not settle (indeterminate toast progress). The focus case avoids a blinking caret by pumping zero duration after focus.
- **D12 (size and time):** goldens are cropped to their cell. Budgets to report, not to enforce: PNG total and the added `Full suite` time. If the PNGs exceed 8 MB or the added time exceeds 60 s, stop and ask.
- **D13 (feature scope of the guard):** the guard's list of public widgets comes from source text (class declarations whose `extends` is `StatelessWidget` or `StatefulWidget`, or that implement `PreferredSizeWidget`), filtered by the `show`/`hide` clauses of the export lines in `lib/shared_ui.dart`.
- **D14 (execution):** sequential. The family tasks share the harness interface and add files to the same registry; there is no independent work to split.

## Risks

- **R1:** `windows-latest` may rasterise differently from the owner's Windows 11 (GPU-independent but CPU/SIMD-dependent blur and antialiasing). Mitigation: Task 9 proves goldens on a real CI run before the PR is presented as ready. If they differ, stop and ask the owner; options then are regenerating from a CI artifact or a stated tolerance, neither assumed here.
- **R2:** an oversized repository (about 130 PNGs). Mitigation: cropped cells, D12 budget.
- **R3:** `Full suite` timed step is already near its 240 s warning (docs/ci.md). Mitigation: D12 measurement; split the runner by family if needed (the guard reads the aggregated list and is unaffected).
- **R4:** `ci_workflow_test.dart` and the Gate 1 guard pin the workflow. Mitigation: Task 8 runs `dart test test/architecture` after the workflow edit.

## Review Focus

1. **Flaky frames** (blinking caret, indeterminate progress, focus fade): the same case rendered twice must give identical bytes. Pinned by `golden_determinism_test.dart` (Task 2).
2. **Overflow or clipping in Hebrew/RTL** (longer text, mirrored rows): an overflow exception fails the case; a test renders a deliberately long Hebrew label in a narrow cell and expects the failure to surface. Pinned in Task 2.
3. **A harness that does not apply the theme or language, or draws nothing** (four identical images, or a blank cell, for example the logo asset not loaded): the guard asserts dark ≠ light for every case, en ≠ he for every case not flagged `languageNeutral`, and no golden is a single colour. Pinned in Task 3.
4. **A silent skip** (a non-Windows run, or an `--update-goldens` run that rewrites everything): D9 and D8. Pinned in Tasks 1 and 2.
5. **Orphan, renamed or hand-edited goldens and a stale manifest**: the manifest check (`Core`) and the guard's orphan check. Pinned in Tasks 1 and 3.

## File Structure

| Path | Responsibility |
|---|---|
| `tool/goldens/golden_manifest.dart` | pure Dart: hash a directory of PNGs, parse and render the manifest, diff two manifests, format an `UPDATES.md` entry |
| `tool/goldens/update.dart` | the update command (D8) |
| `test/architecture/golden_manifest_test.dart` | root, pure Dart: manifest equals the PNG bytes; no PNG outside the manifest; tool functions behave (runs in `Core`) |
| `packages/shared_ui/test/support/golden_comparator.dart` | `ZodiannGoldenComparator` (exact; refuses update without a reason) |
| `packages/shared_ui/test/support/golden_harness.dart` | `GoldenCombo`, `GoldenCase`, `GoldenSpec`, `pumpGoldenCell`, `defineGoldenSpec` |
| `packages/shared_ui/test/support/golden_copy.dart` | test-only EN/HE fixture text |
| `packages/shared_ui/test/goldens/specs/{actions,inputs,display,overlays,navigation}_specs.dart` | the specs by family |
| `packages/shared_ui/test/goldens/specs/{all_specs,exclusions}.dart` | the aggregated list; the exclusions with reasons |
| `packages/shared_ui/test/goldens/component_goldens_test.dart` | the runner: one test per spec × case × combo |
| `packages/shared_ui/test/goldens/golden_determinism_test.dart`, `golden_harness_test.dart` | harness self-tests (Review Focus 1, 2, 4) |
| `packages/shared_ui/test/goldens/golden_coverage_guard_test.dart` | the coverage guard (Review Focus 3, 5) |
| `packages/shared_ui/test/goldens/images/**`, `MANIFEST.sha256`, `UPDATES.md` | the goldens, their manifest, the log |
| `docs/ui-goldens.md`; `docs/ci.md`; `.github/workflows/ci.yml`; `.gitignore` | workflow doc; CI notes; failure-image upload; ignore Flutter's failure folder |

---

### Task 1: The manifest tooling and the guarded comparator

**Files:**
- Create: `tool/goldens/golden_manifest.dart`, `test/architecture/golden_manifest_test.dart`, `packages/shared_ui/test/support/golden_comparator.dart`, `packages/shared_ui/test/goldens/golden_harness_test.dart` (comparator group only here)
- Modify: root `pubspec.yaml` (add `crypto` to `dev_dependencies` if the root does not already have it)

**Interfaces:**
- Produces (`golden_manifest.dart`): `Map<String, String> hashImages(Directory images)` (relative posix path to lowercase sha256, `.png` only, sorted); `String renderManifest(Map<String, String>)`; `Map<String, String> parseManifest(String)` (throws `FormatException` on a malformed or unsorted line); `({List<String> added, List<String> changed, List<String> removed}) diffManifests(Map<String, String> before, Map<String, String> after)`; `String formatUpdateEntry({required DateTime date, required String reason, required diff})`.
- Produces (`golden_comparator.dart`): `class ZodiannGoldenComparator extends LocalFileComparator` with constructor `ZodiannGoldenComparator(Uri testFile, {Map<String, String>? environment})`; `compare` is Flutter's exact comparison; `update` throws `StateError` naming `tool/goldens/update.dart` unless `ZODIANN_GOLDEN_UPDATE_REASON` is non-empty in `environment` (default `Platform.environment`).

- [ ] **Step 1: Write the failing tests.**
  - `golden_manifest_test.dart` (root): `hashImages` of a temp directory with two PNG-named files and one `.txt` returns exactly the two, sorted, with the known sha256 of their bytes; `renderManifest`/`parseManifest` round-trip; `parseManifest` rejects an unsorted manifest and a line with a wrong hash length; `diffManifests` reports one added, one changed, one removed path; `formatUpdateEntry` contains the ISO date, the reason and every path. Then the repo check: `hashImages(packages/shared_ui/test/goldens/images)` equals `parseManifest(MANIFEST.sha256)` (a missing directory or manifest is an empty map and passes, so it can land before any golden exists).
  - `golden_harness_test.dart`, group `comparator`: `update` with an empty environment throws and names `tool/goldens/update.dart`; with the reason set it writes the bytes; `compare` of two 4 × 4 PNGs differing in one pixel returns false (build the PNGs with `dart:ui` in the test).
- [ ] **Step 2:** run `dart test test/architecture/golden_manifest_test.dart` (root) and `flutter test test/goldens/golden_harness_test.dart` (in `packages/shared_ui`). Expected: FAIL, files not found.
- [ ] **Step 3:** implement the two files to the interfaces above. The manifest line format is `<sha256>␣␣<path>`, `\n` line endings, trailing newline, sorted by path.
- [ ] **Step 4:** rerun both. Expected: PASS.
- [ ] **Step 5:** `dart analyze` and `dart format --set-exit-if-changed` on the new files exit 0; commit `test(ZOD-UI-015): add the golden manifest tooling and guarded comparator`.

### Task 2: The harness, proved on one component

**Files:**
- Create: `packages/shared_ui/test/support/golden_harness.dart`, `golden_copy.dart`, `packages/shared_ui/test/goldens/specs/display_specs.dart` (Banner only for now), `specs/all_specs.dart`, `component_goldens_test.dart`, `golden_determinism_test.dart`; extend `golden_harness_test.dart`
- Generate: Banner goldens

**Interfaces:**
- Produces: `enum GoldenCombo { darkEn, darkHe, lightEn, lightHe }` with `String get name` (`dark-en` …), `ThemeData get theme`, `bool get hebrew`.
- `typedef GoldenBuilder = Widget Function(GoldenCombo combo, GoldenCopy copy)`.
- `class GoldenCase { const GoldenCase({required String id, required GoldenBuilder build, Size size = const Size(360, 200), bool focusFirst = false, bool languageNeutral = false, Duration pump = const Duration(milliseconds: 400)}); }`
- `class GoldenSpec { const GoldenSpec({required String component, required List<String> covers, required List<GoldenCase> cases}); }` where `covers` are the widget class names the cases must actually build (generic suffixes dropped).
- `Future<void> pumpGoldenCell(WidgetTester tester, GoldenSpec spec, GoldenCase c, GoldenCombo combo)` and `void defineGoldenSpec(GoldenSpec spec)` (registers one `testWidgets` per case × combo, named `<Component> <case> <combo>`, compares against `images/<Component>/<case>.<combo>.png`, installs `ZodiannGoldenComparator`).
- `class GoldenCopy` with `String pick(String en, String he)`; and `golden_copy.dart` fixtures.
- `final List<GoldenSpec> allGoldenSpecs`.
- Behaviour fixed by D2, D9, D11, plus: after pumping, every `covers` class is found in the tree (match on `runtimeType.toString()` up to the first `<`); the focus case calls `requestFocus` on the first focusable with traditional highlight mode and pumps zero duration.

- [ ] **Step 1: Write the failing tests.**
  - `golden_harness_test.dart`, group `harness`: `GoldenCombo` has exactly four values with the four names; a spec whose `covers` names a class its case does not build fails with a message naming the class; on a non-Windows host with `CI` unset the generated tests are skipped with a reason, and with `CI` set `defineGoldenSpec` throws (inject host and environment through optional named parameters `isWindows` and `environment`); a deliberately long Hebrew label in a 60 px cell makes the case fail with the overflow (use `expectLater` on the thrown flutter error).
  - `golden_determinism_test.dart`: render each of these twice in one process and expect identical PNG bytes: a banner (both combos he), a focused `ZodiannTextField` (the blinking-caret case), and an indeterminate progress `ZodiannToast`. Capture through the harness's `renderGoldenBytes(tester, spec, case, combo)` (Produces: returns `Uint8List`; `defineGoldenSpec` uses it).
- [ ] **Step 2:** run both files. Expected: FAIL (missing harness).
- [ ] **Step 3:** implement the harness and the Banner spec (`neutral`, `danger`; `states` case; `covers: ['ZodiannBanner']`). For the determinism cases add minimal throwaway specs inside the determinism test file (not registered in `allGoldenSpecs`).
- [ ] **Step 4:** run the harness and determinism files. Expected: PASS (the determinism test passing for the caret and the progress toast is the evidence for D11; if it fails, fix the harness pumping, not the test).
- [ ] **Step 5:** generate the Banner goldens through the sanctioned path is not available yet; run once with `ZODIANN_GOLDEN_UPDATE_REASON="ZOD-UI-015 initial goldens" flutter test --update-goldens test/goldens/component_goldens_test.dart`, then write the manifest by calling `renderManifest(hashImages(...))` from a one-line `dart run` (Task 8 replaces this with the tool). Re-run `flutter test test/goldens/component_goldens_test.dart` without the flag: 4 tests pass (the Banner `states` case × 4 combinations; the two variants sit in one sheet), and `images/ZodiannBanner/` holds 4 PNGs. Open each of the four PNGs (Read tool) and confirm: dark differs from light, Hebrew is right-to-left with Hebrew glyphs, nothing is clipped.
- [ ] **Step 6:** `dart test test/architecture/golden_manifest_test.dart` passes with the real manifest; commit `test(ZOD-UI-015): add the golden harness and the banner goldens`.

### Task 3: The coverage guard (written first, RED until the families land)

**Files:**
- Create: `packages/shared_ui/test/goldens/golden_coverage_guard_test.dart`, `packages/shared_ui/test/goldens/specs/exclusions.dart`

**Interfaces:**
- Produces: `const Map<String, String> goldenExclusions` (class name to reason, planned entries per D6).
- Consumes: `allGoldenSpecs`, `GoldenCombo`.

- [ ] **Step 1: Write the guard tests** (run from the package root, reading `lib/` as text):
  - `discovers the public widgets`: a pure function over source text returns the class names; unit-tested on three snippets (a `StatelessWidget`, a `StatefulWidget<T>`, a class `extends StatelessWidget implements PreferredSizeWidget`, plus a private `_Foo extends StatelessWidget` and a `final class Bar extends ChangeNotifier` which must not be returned) and on the export clauses (`show`, `hide`, plain export).
  - `every public widget is covered or excluded`: the discovered set from `lib/src/widgets` and `lib/src/icons`, minus `goldenExclusions`, is a subset of the union of every spec's `covers`; the failure message lists the missing class names and says to add a spec (`docs/ui-goldens.md`).
  - `exclusions are honest`: each exclusion names a discovered class, has a reason of at least 20 characters, and is not also covered.
  - `every covered name is a real public widget` (no stale `covers`).
  - `every case has its four goldens and no orphan exists`: for each spec × case × combo the PNG exists; no PNG under `images/` is outside that set.
  - `the images are real`: for each case dark ≠ light by bytes; en ≠ he unless `languageNeutral`; each PNG decodes to more than one distinct colour.
- [ ] **Step 2:** run it. Expected: the unit tests pass; `every public widget is covered or excluded` FAILS listing every component except `ZodiannBanner` (this is the RED the family tasks turn green).
- [ ] **Step 3:** add `exclusions.dart` with the D6 entries. Expected: only the missing-coverage test still fails.
- [ ] **Step 4:** commit `test(ZOD-UI-015): add the golden coverage guard` (the branch is red locally on this one test until Task 7; nothing is pushed before Task 7).

### Tasks 4 to 7: The component families

Each family task follows the same steps; it adds a specs file, registers it in `all_specs.dart`, generates its goldens with the `ZODIANN_GOLDEN_UPDATE_REASON` form of Task 2 Step 5 (rewriting the manifest), opens each new PNG with the Read tool and confirms the four combinations look right (themes differ, Hebrew mirrored, nothing clipped, focus ring visible in the focus case), then reruns the runner, the guard and the root manifest test and commits. The guard's missing list must shrink by exactly the family's classes.

**Per-component cases** (all `states` plus `focus` where marked F; the implementer chooses fixture text per D-constraints; sheet means variants and sizes shown together):

| Task | Component | `states` shows | F |
|---|---|---|---|
| 4 `actions_specs.dart` | `ZodiannButton` | 5 variants plus `dangerSolid` × regular and small, with and without icon, one disabled row | F |
| | `ZodiannIconButton` | `plain` and `boxed`, enabled and disabled | F |
| | `ZodiannPlayButton` | play and pause, enabled and disabled | F |
| 5 `inputs_specs.dart` | `ZodiannTextField` | empty, filled, error, disabled | F |
| | `ZodiannSelectField` | closed with value, closed empty, disabled | F |
| | `ZodiannSegmentedControl` | 3 segments, each selection state, disabled | F |
| | `ZodiannSwitch` | on, off, disabled both (`languageNeutral`) | F |
| | `ZodiannOrbStepper` | mid value, at minimum, at maximum | F |
| | `ZodiannRadioList` | selected, unselected, disabled option | F |
| 6 `display_specs.dart` | `ZodiannTag` | all 8 variants | |
| | `ZodiannBodyChip` | on, off | |
| | `ZodiannPanel` (with head) | panel with head and body | |
| | `ZodiannTable` | header, plain, selected and disabled rows, both densities | |
| | `ZodiannLogo` | both logo variants (`languageNeutral`) | |
| | `ZodiannIcon` | all 33 icons in a grid (`languageNeutral`) | |
| 7 `overlays_specs.dart`, `navigation_specs.dart` | `ZodiannToast` | the four kinds (progress pumped at a fixed duration) | |
| | `ZodiannToastHost` | host with one toast shown through the controller | |
| | `ZodiannDialog` | on a scrim, with its two buttons | F |
| | `ZodiannDrawer` | phone width, with groups, an active item | F |
| | `ZodiannTopBar` | with actions | F |

(Banner is already covered by Task 2.)

- [ ] **Task 4 steps:** the five generic steps above for the actions family; commit `test(ZOD-UI-015): golden coverage for the buttons`.
- [ ] **Task 5 steps:** the inputs family; commit `test(ZOD-UI-015): golden coverage for the inputs`.
- [ ] **Task 6 steps:** the display family; commit `test(ZOD-UI-015): golden coverage for the display components`.
- [ ] **Task 7 steps:** the overlay and navigation families. At the end the whole guard is green: run `flutter test test/goldens` (all pass) and record the number of tests and the PNG count and total size (D12). Commit `test(ZOD-UI-015): golden coverage for overlays and navigation`.

### Task 8: The update tool, the docs and the CI step

**Files:**
- Create: `tool/goldens/update.dart`, `docs/ui-goldens.md`
- Modify: `docs/ci.md`, `.github/workflows/ci.yml`, `.gitignore`, `packages/shared_ui/test/goldens/UPDATES.md` (created by the tool, first entry: the initial goldens)

**Interfaces:**
- Consumes: `golden_manifest.dart`.
- Produces: `dart run tool/goldens/update.dart --reason "<text>" [--only <Component>] [--flutter <path>]`; exit 0 on success, 64 on usage error (no reason, or non-Windows).

- [ ] **Step 1: Write the failing tests** in `test/architecture/golden_manifest_test.dart`: the tool's argument parser (`parseUpdateArgs`, exported from `update.dart`) rejects a missing or blank reason and a non-Windows host (injected), accepts `--only Banner`, and builds the `flutter test` argument list `[test, --update-goldens, test/goldens/component_goldens_test.dart, --plain-name, Banner]` with `--only` and without it.
- [ ] **Step 2:** run it. Expected: FAIL.
- [ ] **Step 3:** implement the tool (run in `packages/shared_ui` with the reason in the environment, rewrite the manifest, append `formatUpdateEntry` to `UPDATES.md`, print the added/changed/removed paths, change nothing when nothing differs).
- [ ] **Step 4:** rerun. Expected: PASS. Then run the tool for real with `--reason "initial goldens for every shared_ui component"` over the committed goldens: it must report no change (a second proof of determinism); create the first `UPDATES.md` entry by hand-free means: temporarily delete one Banner PNG, run the tool with `--only Banner`, expect it to report that one file added, and keep the resulting log entry as the file's first entry. (The restored PNG's bytes must equal the original: `git diff --stat` on `images/` is empty.)
- [ ] **Step 5:** write `docs/ui-goldens.md`: what is compared and why Windows only, the four combinations, how to add a component (spec file, `covers`, exclusion rules, the guard message), how to update deliberately (the tool, review of every changed PNG with the Read tool, commit PNGs, manifest and log together), the known limits (D4 hover and pressed; feature screens; non-Windows), and how a CI failure is read (the failure artifact). Add a section to `docs/ci.md` pointing to it, and the `full` job step `actions/upload-artifact` (same pinned SHA as the existing one) named `golden-failures`, `if: failure()`, path `packages/shared_ui/test/goldens/images/failures`, `if-no-files-found: ignore`. Add `packages/shared_ui/test/goldens/images/failures/` to `.gitignore`.
- [ ] **Step 6:** `dart test test/architecture` (root; the workflow and Gate 1 guards, R4) passes; `dart format`, `dart analyze` clean. Commit `docs(ZOD-UI-015): document the golden workflow; add the update tool and the failure artifact`.

### Task 9: Verification, proofs and records

**Files:**
- Modify: the task file's status and notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` (Completed Tasks, Current Task, Next Recommended Task, Verification, Git State)

- [ ] **Step 1: Existing tests unchanged.** `git diff --stat main -- packages/shared_ui/test/widgets packages/shared_ui/test/support/button_harness.dart packages/shared_ui/test/fonts design-reference` shows nothing; the new files only add.
- [ ] **Step 2: Full local runs**, each package alone: `flutter test` in `packages/shared_ui` (all pass, count recorded with the added time against the previous full run, D12), `dart test test/architecture` at the root, `dart run melos run lint` exit 0 (read the exit code of the pinned `dart`).
- [ ] **Step 3: Criterion 1, local mutation proof.** Scratch edit (not committed): add 1 px to a padding in `zodiann_banner.dart`, run `flutter test test/goldens/component_goldens_test.dart`: the Banner cases fail in all four combinations with the failure images written; revert with `git checkout -- <file>`; confirm `git status` shows no scratch change. A second mutation: change one dark token value; the dark cases fail and the light cases of the same component pass.
- [ ] **Step 4: Update-workflow proof.** `flutter test --update-goldens` without the reason is refused (message names the tool); a hand-edited PNG (flip one byte, uncommitted) fails `dart test test/architecture/golden_manifest_test.dart`; restore it.
- [ ] **Step 5: Criterion 2.** The guard is green; record the discovered public widget count, the covered count and the exclusion count. Add a throwaway `class ZodiannScratch extends StatelessWidget` to `lib/src/widgets/` with an export line: the guard fails naming it; remove both.
- [ ] **Step 6: CI proof (needs the owner's go-ahead for the extra branch).** Push the task branch, open the PR into `main`, and wait for `Full suite` on `windows-latest`: all golden tests must pass against the locally generated goldens (R1). Then push a throwaway branch from the task head with the one-pixel Banner edit, open a draft PR from it, confirm `Full suite` fails and `golden-failures` is uploaded, and close the draft unmerged. Record the run links. If the first run differs from the local goldens, stop and report (R1).
- [ ] **Step 7: Independent review** of the whole branch by a fresh reviewer (`requesting-code-review`); resolve Important findings test-first.
- [ ] **Step 8: Records**, only after the above: tick the task's two acceptance criteria with the evidence, set Status Done (the task's "ongoing" note stays: new components add specs), update `TASKS.md`, `PROGRESS.md` (verification evidence names the commands, results and the code head), commit `docs(ZOD-UI-015): record verification`, push, then `docs(ZOD-UI-015): record PR link`.

## Plan review

_Pending: the `plan-reviewer` runs before this plan is presented._
