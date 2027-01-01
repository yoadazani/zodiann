# ZOD-L10-005 Never-Mirrored Exceptions Stay Unmirrored Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Prove, and keep proven, that the wheel drawing and the square draw identical pixels in English and Hebrew, and that no number on any screen reverses its digit order in Hebrew (L-6, L-14, MASTER.md §13).

**Architecture:** Tests only; production code changes only if a test finds a defect, and then test-first in this branch. (1) A wheel pixel-identity test: the assembled `WheelScreen` is pumped in `en` and `he`, and the wheel canvas's own repaint-boundary image is compared. The square half already exists (`square_ltr_test.dart`, ZOD-SQR-016) and is reused, not copied. (2) A digit-order probe: after a screen is pumped in Hebrew, every text paragraph in the render tree is scanned for numeric tokens, and each token's characters must run left to right on screen. The probe is applied to the wheel, square, saved-squares, settings and about screens.

**Tech Stack:** Flutter 3.50.0 widget tests, `RenderRepaintBoundary.toImage`, `RenderParagraph.getBoxesForSelection`, `flutter_riverpod`, `shared_ui` themes and bundled fonts.

**Spec:** `assets/zodiann-specification.md` L-6 (line 572), L-14 (line 586); `design-reference/zodiann/MASTER.md` §13; task file `docs/development/localization/ZOD-L10-005-verify-never-mirrored-exceptions-stay-unmirrored.md`.

## Global Constraints

- L-6: the placement of the signs on the wheel and the direction of the Gann spiral are identical in Hebrew and English. MASTER §13 "Never mirrored": the wheel drawing, the square (scroll origin and axis labels), the Gann formula block, and numbers.
- L-14: Western digits (0-9) in both languages.
- Only the canvases are exempt from mirroring; the chrome around them mirrors (L-4, ZOD-L10-004). Do not weaken or duplicate the ZOD-L10-004 mirror tests.
- Hebrew is driven by `Locale('he')` through the app's own localization delegates, as in the app. Never set a `Directionality` by hand to simulate it.
- Compare two renders made in the same run. No golden files (the repo has none; CI runs on Ubuntu and Windows).
- Arrows that express reading order flip in Hebrew (MASTER §13) and are not digits: the probe ignores them.
- Isolation of Latin runs (ZOD-L10-006), digit script (ZOD-L10-012) and screenshots against the design reference (ZOD-L10-015) are out of scope.
- Low-memory rule: run one package at a time; after an interruption rerun only what is left. Pinned SDK by path: `"$HOME/fvm/versions/3.50.0/bin/flutter"`, not `fvm.bat` (the launcher swallows exit codes; read pass or fail from the counts).
- No physical device is needed (layout and raster identity, not performance).

## Findings from planning (measured, 2026-12-31)

- **Same canvas, same state, `en` against `he`: 0 differing pixels** for the three fixed layers, the body markers (including a retrograde one), the pointer, and the full layer list the real screen builds (desktop and compact proportions), when both are drawn at the same position.
- **The wheel's pixels depend on where it sits on the page.** One `en` canvas drawn at x = 0 and again at x = 490 differs in 49 pixels (anti-aliased tick edges); `en` at x = 490 against `he` at x = 490 differs in 0. In the assembled screen the Hebrew wheel sits at a different x (desktop 135 in `en`, 625 in `he`), so a crop of the page raster shows 20 (834 wide) and 66 (1440 wide) false differences and 0 at 390 wide. The comparison therefore must not crop the page: it must capture the canvas's own repaint boundary (`WheelCanvas` builds `RepaintBoundary` inside its `LayoutBuilder`), whose image does not depend on page position. This is decision D1.
- **The design-reference pair is not pixel-identical.** Cropping the wheel (radius 330 px around its centre, mirrored positions 475 and 965 at 1440 wide) from `01-zodiac-wheel_desktop_en_dark.png` and `..._he_dark.png` gives 1,977 differing pixels, spread over the ring's ticks and labels (the mock-up is an HTML render). The task file calls these "the exact pixel-identity reference pairs"; they are not, so they cannot be an assertion (decision D2; open item for the owner, see below).
- **The digit-order probe works.** On the real Hebrew wheel screen it scans 61 numeric tokens at 390 wide and 57 at 1440 wide, 0 reversed. On a plain right-to-left `Text` it flags `3:45–4:10`, `12:30-13:45` and `9.11.2026 12:00` as reversed (neutral characters between digits resolve to the right-to-left direction) and passes `17°03′`. A bare `Text` containing such a range in the app would therefore fail.
- Existing coverage this task builds on: `packages/feature_square/test/layout/square_ltr_test.dart` (square pixel identity, six tests, ZOD-SQR-016); `packages/feature_wheel/test/wheel_rtl_mirror_test.dart` (the canvas keeps its rect and a left-to-right `Directionality`); `test/support/mirror_probe.dart` in each package.

## Review Focus

- Wheel switched to Hebrew while on screen (the `WheelTextCache` must rebuild; a stale English cache would still match if the fonts agree). Pinned in Task 1.
- Wheel with the pointer away from 0° and a retrograde body (rotation and the `℞` label are the likeliest places for a direction branch). Pinned in Task 1.
- Light theme. Pinned in Task 1.
- Ranges, signed values and date plus time pairs (`3:45–4:10`, `−5`, `22.11.26  07:36`): the cases where neutral characters reverse a number. Pinned in Task 2.
- A date that wraps onto a second line at a narrow width must not read as reversed (line-aware order check). Pinned in Task 2.
- A sweep that finds no numbers passes vacuously. Each sweep asserts a floor on the token count and the presence of specific token shapes. Pinned in Tasks 3 to 5.

## Decisions

- **D1.** The wheel is compared through `RenderRepaintBoundary.toImage` on the boundary inside `WheelCanvas`, not by cropping the page raster (Findings). The full RGBA bytes are compared; the count of differing pixels must be 0, and the failure message shows the count, not the bytes.
- **D2.** The design-reference PNG pair is not used as an assertion because it is not identical (Findings). The test compares the Flutter app against itself in the two languages, which is what "EN and HE builds of the same app state" asks for. Reported to the owner as an open item.
- **D3.** Digit order means: within each numeric token of a rendered paragraph, the characters' on-screen x positions never decrease along one line. Across a line break the tops must not decrease. This is read from `RenderParagraph.getBoxesForSelection` after layout, so it tests what the user sees, not the string. Text drawn by `CustomPaint` (the two canvases) is covered by the pixel-identity tests, not by this probe.
- **D4.** The probe is one helper file copied byte-identically into `packages/feature_wheel/test/support/`, `packages/feature_square/test/support/` and `apps/astro_mobile/test/support/` (a package cannot import another's `test/`; the repo already does this with `mirror_probe.dart`). Each copy starts with a comment naming the other two. Each sweep file also carries one control test that the probe flags a reversed range, so a broken copy fails where it is used.
- **D5.** The numeric token pattern is: an optional sign (`+`, `-`, U+2212), a digit, then any run of digits, `. , : /`, spaces, `° ′ ″ %`, en dash, U+2212, `+`, `-`, ending on a digit or `° ′ ″ %`. Lone digits are tokens. Letters end a token.
- **D6.** A defect the probe finds in production code is fixed in this branch, test-first (the probe on that screen is the failing test). A defect whose cause is an unisolated Latin run (ZOD-L10-006) or a non-Western digit (ZOD-L10-012) is not fixed here: it is recorded as an open item and the screen's sweep names it in a `skip` with the reason, not silently dropped.

## Reference-pair handling

The two reference PNG pairs named in the task file are not pixel-identical in the wheel region (1,977 px; the square pair was not measured). The mock-ups are not regenerated. The task file's wording is corrected (Design Reference and Notes), and the evidence for identity is the app compared with itself (D1, D2).


---

### Task 1: The wheel canvas renders the same in both languages

**Files:**
- Create: `packages/feature_wheel/test/layout/wheel_ltr_test.dart`
- Create: `packages/feature_wheel/test/support/canvas_raster.dart` (new because the existing `captureBytes` in `wheel_capture.dart` is keyed to the `onSurface` frame of `pumpWheelCanvas` and cannot find the boundary inside the assembled screen; it follows the same pattern: `toImage` and `toByteData` inside `tester.runAsync`, then `image.dispose()`)
- Modify: `packages/feature_wheel/test/support/screen_harness.dart`: `pumpWheelScreen` gains `bool light = false` (passed as `themeMode`; default keeps every other test unchanged; the whole `feature_wheel` suite is run in Task 6)

**Interfaces:**
- Consumes: `pumpWheelScreen(tester, {size, locale, ...})` (`test/support/screen_harness.dart`); `WheelCanvas` (`state`, `proportions`, `layers`); `wheelClockProvider` and `testMoment` (`test/support/test_moment.dart`); `loadWheelTextFonts`, `loadWheelMediumFonts`, `loadWheelGlyphFonts` (`test/support/load_wheel_fonts.dart`).
- Produces: `Future<({Size size, List<int> rgba})> canvasRaster(WidgetTester tester)` in `canvas_raster.dart` (or private in the test): finds the first `RenderRepaintBoundary` below the `WheelCanvas` render object, returns `toImage` and `toByteData` run inside `tester.runAsync`, disposing the image.

- [ ] **Step 1: Write the tests** (`setUpAll` loads the three font sets; a view of `Size(width, 2400)`).
  - `'L-6: the wheel canvas is the same in English and Hebrew at $width'` for width in 390, 834, 1440, dark: pump `en`, `pumpAndSettle`, capture; pump `he`, `pumpAndSettle`, capture; equal sizes and 0 differing pixels. Also assert `Localizations.localeOf` of the second pump is `he` and `Directionality.of` of the screen is `rtl`, so the Hebrew run is real.
  - `'L-6: the light theme too'`: 834 wide, light theme (`light: true`).
  - `'L-6: the pointer away from 0° and a retrograde body too'`: `FakePort(speeds: {Body.mercury: -1})` (`fake_port.dart` already supports `speeds`; no change to `FakePort`), the pointer at 312.4° through `wheelStateProvider`, 1440 wide.
  - `'L-6: the wheel pumped again in Hebrew'` is the plain en-then-he comparison above; it is not a live switch (`pumpWheelScreen` builds a new `ProviderScope`, toast controller and port each call). The live switch is `'L-6: switching the language on screen draws the Hebrew wheel'`: a test-local wrapper holding a `ValueNotifier<Locale>` that rebuilds `MaterialApp.locale`, with the same providers, so `WheelCanvas` stays mounted; capture in `en`, set the notifier to `he`, `pumpAndSettle`, capture; equal.
  - `'the comparison sees a difference'`: capture, change the pointer longitude by 1°, capture; the two differ. Guards against a comparison that always passes.
- [ ] **Step 2: Run** from `packages/feature_wheel`: `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/layout/wheel_ltr_test.dart`. Expected: PASS (the behaviour exists). A failure is a real finding: stop, find the cause, fix test-first.
- [ ] **Step 3: Prove the tests can fail.** Apply each mutant alone, run, record the failing test names, revert with `git diff --exit-code -- lib`.
  - M1, `lib/src/canvas/wheel_canvas.dart`: wrap the `CustomPaint` in `Transform.flip(flipX: Localizations.localeOf(context).languageCode == 'he', child: ...)`. Expected: the language tests fail.
  - M2, same file: when the locale is `he`, set the painter's `labelStyle` `fontSize` to `+ 1`. Expected: the language tests fail (labels differ).
  - M3, `lib/src/canvas/wheel_text_cache.dart`: make the cache key ignore the style so a language switch keeps old text. Expected: the live-switch test fails, or, if the fonts agree so the pixels still match, record that this test cannot see a stale cache and say so in the plan record (the cache has its own test, `test/canvas/wheel_text_cache_test.dart`).
- [ ] **Step 4: Commit** `test(ZOD-L10-005): the wheel canvas renders the same in English and Hebrew`

### Task 2: The digit-order probe

**Files:**
- Create: `packages/feature_wheel/test/support/digit_order_probe.dart`

**Interfaces:**
- Produces: `class DigitOrderReport { final int tokens; final List<String> reversed; final Set<String> shapes; }` and `DigitOrderReport scanDigitOrder(WidgetTester tester)`: walks `tester.binding.renderViews.first` recursively, and for every `RenderParagraph` applies D3 and D5 to `text.toPlainText(includePlaceholders: false)`. `reversed` holds `"<token>" in "<paragraph text>"` per violation. `shapes` is the set of every shape name that matches some token (a token can match several): `degree` (contains `°`), `date` (`d.m.y`), `time` (`h:mm`), `range` (an en dash or hyphen between digits), `plain` (digits only).
- Consumes: nothing from other tasks.

- [ ] **Step 1: Write the probe's own tests** in `packages/feature_wheel/test/layout/digit_order_sweep_test.dart` (the same file Task 3 extends): a `Directionality(rtl)` `Text` (inside a `MaterialApp` with the bundled Plex fonts loaded, so glyphs have boxes) of `'שמש 3:45–4:10 ו-12:30-13:45 ו 17°03′ ו 9.11.2026 12:00'`: `reversed` has exactly three entries (the range, the second range, the date and time) and `17°03′` is not among them; a left-to-right `Directionality` with the same text has no reversed entries; a 40-wide `SizedBox` around `'9.11.2026 12:00'` that wraps to two lines is not reported (line-aware order).
- [ ] **Step 2: Run** the file; Expected: FAIL (`scanDigitOrder` is not defined).
- [ ] **Step 3: Implement `scanDigitOrder`** per D3 and D5: for each token, take the first box of `getBoxesForSelection` of each character; skip characters with no box; a decrease of `left` is a violation only when `top` did not increase.
- [ ] **Step 4: Run** the file; Expected: PASS.
- [ ] **Step 5: Copy** the file byte-identically to `packages/feature_square/test/support/digit_order_probe.dart` and `apps/astro_mobile/test/support/digit_order_probe.dart`, with the same header comment of D4 in all three, so the three files stay byte-identical. The step's check is `git diff --no-index --exit-code` between each pair.
- [ ] **Step 6: Commit** `test(ZOD-L10-005): the digit-order probe`

### Task 3: No number reverses on the wheel screen

**Files:**
- Modify: `packages/feature_wheel/test/layout/digit_order_sweep_test.dart`

**Interfaces:**
- Consumes: `scanDigitOrder` (Task 2); `pumpWheelScreen` with `Locale('he')`.

- [ ] **Step 1: Write the sweep** for widths 390, 834 and 1440 (dark), and 390 light: pump `he`, `pumpAndSettle`, `scanDigitOrder`; expect `reversed` is empty, `tokens >= 40` (a floor, not an exact count; measured 61 and 57, and the light variant may have fewer), and `shapes` contains `degree`, `date` and `time`. Add a variant with the crossings table filled with results (the screen harness's `search` parameter with a result list) so the dates in the table are present.
- [ ] **Step 2: Run** from `packages/feature_wheel`; Expected: PASS today (measured: 61 and 57 tokens, 0 reversed). If a screen fails, fix it test-first per D6.
- [ ] **Step 3: Prove it can fail.** A mutant counts only if it changes a string holding a neutral character between digits (en dash, hyphen, a space-separated date-time pair in one `Text`) or an `InlineSpan` mix, and the sweep is shown failing for it. Mutant M4: in `lib/src/crossings/wheel_crossing_results.dart` (read lines 120-145 and 215-260) find the `Text` or `Text.rich` that holds a date and time together or a range, and change it to join them with ` – ` in one string AND remove that `Text`'s `textDirection: TextDirection.ltr` (or its `Directionality(ltr)` wrapper), so the paragraph inherits the right-to-left direction (a string still forced left to right does not reverse, so the join alone proves nothing). Expected: the sweep fails for that combined change. If no such string exists on the screen, say so in the plan record and rely on the control test (D4). Revert.
- [ ] **Step 4: Commit** `test(ZOD-L10-005): no number reverses on the Hebrew wheel screen`

### Task 4: No number reverses on the square screen

**Files:**
- Create: `packages/feature_square/test/layout/digit_order_sweep_test.dart`
- Create: `packages/feature_square/test/support/digit_order_probe.dart` (Task 2, step 5)

**Interfaces:**
- Consumes: `pumpSquare`, `squareStateProvider`, `FakeClock`, `squareOverrides`, `loadCellFonts` (`test/support/`); the helpers `square_ltr_test.dart` uses to select a cell.

- [ ] **Step 1: Write the sweep** with the control test of D4. Pump `SquareScreen` (the whole screen, not the scroller) in `he` at 390, 834 and 1440, for each `SquareMode.values` and sides 9 and 17 (each combination its own `testWidgets`, one pump per test, because the harness resets the view only at test end; low-memory rule), with one cell selected so the details panel (dates, the formula block, compass text) is on screen: `reversed` empty, `tokens >= 25`, shapes contain `date`.
- [ ] **Step 2: Run** from `packages/feature_square`; Expected: PASS, or a finding to fix test-first (D6).
- [ ] **Step 3: Prove it can fail.** Same rule as Task 3 (a pure-digit value such as `22.11.26` or `81` stays left to right without an island, so removing one proves nothing). Mutant M5: in `lib/src/details/square_cell_details_parts.dart` pick a string holding a range or a date-time pair (read the file), and join its parts with ` – ` in one string AND remove its `Directionality(ltr)` island or `ltr: true` (`_Row`) so it inherits right-to-left. Expected: the sweep fails for that combined change. If none exists, say so and rely on the control test. Revert.
- [ ] **Step 4: Run the existing square half unchanged**: `test/layout/square_ltr_test.dart`; Expected: PASS, six tests. This file is the criterion-1 square evidence; do not edit it.
- [ ] **Step 5: Commit** `test(ZOD-L10-005): no number reverses on the Hebrew square screen`

### Task 5: No number reverses on the app's other screens

**Files:**
- Create: `apps/astro_mobile/test/localization/digit_order_sweep_test.dart`
- Create: `apps/astro_mobile/test/support/digit_order_probe.dart` (Task 2, step 5)

**Interfaces:**
- Consumes: `pumpAt(tester, child, {width, height, locale, overrides, scroll})` (`test/support/page_harness.dart`); the overrides and fakes `rtl_mirror_test.dart` uses for saved squares (`FakeSquareStore`, `squareStoreProvider`, `squareTimeZoneProvider`); `loadPlexFonts`.

- [ ] **Step 1: Write the sweep** with the control test of D4: `SavedSquaresScreen` with at least three saved squares of different dates, `SettingsScreen`, `AboutScreen`, each pumped in `he` at 390 and 1440 (`height: 2400`, `scroll: false`): `reversed` empty; floors: saved squares `tokens >= 6` and shape `date`; settings `tokens >= 2` (the time-zone label `Asia/Jerusalem (UTC+2)` and the date example); about `tokens >= 4` (versions, the 1900 to 2100 range).
- [ ] **Step 2: Run** from `apps/astro_mobile`; Expected: PASS, or a finding (D6). A token that is part of an unisolated Latin run goes to a `skip` with the ZOD-L10-006 reason, never to a weaker assertion.
- [ ] **Step 3: Prove it can fail.** Same rule as Task 3. Mutant M6: find the `Text` in `lib/src/saved/` that shows a saved square's date or number (read `saved_square_row.dart`; `saved_squares_screen.dart:77-85` isolates only the name in the delete-dialog title, which is not on screen, so it is not the target) and insert ` – ` between two numbers in one string (if the target `Text` forces left to right, remove that too). Expected: the saved-squares sweep fails. If no production mutation makes the probe fail, the control test (D4) is the only proof and the plan record says so. Revert.
- [ ] **Step 4: Commit** `test(ZOD-L10-005): no number reverses on the Hebrew app screens`

### Task 6: Documentation, review, verification

- [ ] **Step 1:** Tick both criteria in the task file, set its status Done, update `docs/development/TASKS.md`, and add to `docs/PROGRESS.md`: Technical Decisions (D1 to D6), one Architecture Conventions line (new numeric text in a screen must pass `scanDigitOrder` in Hebrew; the canvases are compared through their own repaint boundary, never a page crop), Verification with the commands, counts and commit, Git State. The task file gets a Notes line stating D2 (the reference pair is not identical; the app is compared with itself), so it does not keep the wrong claim. The notes of ZOD-L10-015 get one line: the wheel pixel test and the design-reference pair finding (D2).
- [ ] **Step 2:** One independent review of the whole branch by a fresh reviewer; fix important findings test-first.
- [ ] **Step 3: Verify** with one package at a time: `packages/feature_wheel` (whole suite), `packages/feature_square` (whole suite), `apps/astro_mobile` (`test/localization` and `test/architecture` at least; the whole suite if memory allows), `flutter analyze` and `dart format --set-exit-code` on the new files. Record counts and the branch head.
- [ ] **Step 4:** Commit, push, open the PR into `main`, record the PR link (Section 8 of the workflow).

## Self-review

- Spec coverage: criterion 1 (wheel: Task 1; square: existing `square_ltr_test.dart`, re-run in Task 4 step 4); criterion 2 (Tasks 2 to 5); the task's "numbers" exception (Tasks 3 to 5) and L-14 digits are read, not changed. The two reference pairs: handled by D2.
- Placeholder scan: Task 1's retrograde body is `FakePort(speeds: ...)`; Task 3's crossings fixture is chosen by the implementer.
- Types: `scanDigitOrder` and `DigitOrderReport` are named once in Task 2 and used unchanged in Tasks 3 to 5.
- Independence: Tasks 1, 3, 4 and 5 touch different packages and files; they are sequential anyway because Tasks 3 to 5 need Task 2. No subagents: the work is small and shares the probe's interface.

## Plan review

### Round 1 (comprehensive; verdict: approve after corrections)

| ID | Severity | Finding | Action |
|---|---|---|---|
| I1 | Important | M6 targeted `saved_squares_screen.dart:85`, which isolates the name in a dialog title, not a date | Applied: M6 now targets the date or number `Text` in `saved_square_row.dart`; if no production mutation fails the probe, the control test is the only proof and the record says so |
| I2 | Important | M4 and M5 removed an LTR island around pure-digit strings, which stay left to right anyway, so the mutants would survive | Applied: a mutant counts only if it changes a string with a neutral character between digits (en dash, hyphen, date-time pair in one `Text`) |
| I3 | Important | Task 1 re-planned a capture helper and a `FakePort` change | Applied: `canvas_raster.dart` is new and why; retrograde uses `FakePort(speeds: {Body.mercury: -1})`, no `FakePort` change |
| I4 | Important | The "live switch" test was a fresh pump | Applied: plain en-then-he test renamed; a real live switch uses a `ValueNotifier<Locale>` wrapper |
| I5 | Important | `pumpWheelScreen` has no light theme | Applied: `light = false` parameter, whole `feature_wheel` suite run in Task 6 |
| M1 | Minor | Control test needs fonts and a `MaterialApp` | Applied |
| M2 | Minor | `shapes` can overlap | Applied: a set of every matching shape |
| M3 | Minor | Square sweep size and memory | Applied: one `testWidgets` per combination |
| M4 | Minor | `tokens >= 40` is a floor | Applied |
| M5 | Minor | Task file keeps the wrong "pixel-identity" claim | Applied: Task 6 adds a Notes line (D2) |

Open items: none that needed a product decision.

### Round 2 (focused; verdict: approve after corrections)

All ten round 1 corrections verified applied; no stale wording except one cosmetic line.

| ID | Severity | Finding | Action |
|---|---|---|---|
| N1 | Important | M4 and M5 joined digits with an en dash but left the text forced left to right, so the mutants would survive | Applied: both mutants now also remove the `textDirection: ltr` / `Directionality(ltr)` / `ltr: true`, and the sweep must fail for the combined change |
| N2 | Minor | M6 has the same direction caveat | Applied |
| N3 | Minor | Self-review "Placeholder scan" line was stale | Applied |

Open items: none. The two-round limit was reached; nothing unresolved remains.

## Implementation record (2026-12-31)

Done sequentially in one session, no subagents. Commits on the branch, in order: `1b963c2f` (wheel pixel test), `158eda84` (probe), `320887b2` (wheel sweep), the square sweep, `3385fbd9` (the saved-squares fix and the app sweep), the lint fix, `078da356` (the review's fix). Verification evidence is in `docs/PROGRESS.md` (Verification).

**Changes against the plan**
- **Token pattern (D5), after measurement.** A comma followed by a space ends a token (Hebrew prose `2 בדצמבר 2026, 20:00` lists a date and a time); `=` and `≈` join formula parts so a reversed `139² = 19321` is caught; `×` is not a joiner because the size labels `17×17` repeat one number and reversing them changes nothing visible. In a paragraph that contains Hebrew words, a range reverses even when the base direction is left to right, so the probe's left-to-right control uses Latin text.
- **Square sweep shapes.** The details show long-form dates (`15 בנובמבר 2026, 12:00`), so the sweep asserts the `degree` shape, and `time` in datetime mode, not `date`.
- **`pumpWheelScreen`** gained `light` and `localeNotifier` (defaults keep every other test unchanged; the whole `feature_wheel` suite passes).
- **Mutations.** M1 (mirror the canvas) failed 6 of 8 tests. M2 as planned (a Hebrew label font size) **survived**: the layers set their own sizes; replaced by a Hebrew-only `letterSpacing`, which failed 6. M3 (text-cache key ignores the span style) **survived**, as the plan anticipated: a stale cache draws the same pixels when the two languages agree; the cache has its own test. M4 and M5 (remove the left-to-right forcing of a date-time cell and of the squared-number row) failed the sweeps. M6 was replaced by a real finding (below), red before the fix.
- **A defect found by the sweep (D6).** The Hebrew saved-squares row showed `עוגן 21.1.2026 00:00` with the time before the date. Fixed test-first in `saved_square_row.dart` (the anchor is one left-to-right isolate in a right-to-left context; English unchanged); the one existing Hebrew string test was updated.

**Independent review** (one round, a fresh reviewer, read-only): no Critical finding. Important: `toPlainText` substituted a span's `semanticsLabel` for its drawn text, so the probe could read the wrong characters (the square axis sets one); fixed test-first (a control with a semantics label and a widget span was red). Minor: the harness's default locale notifier was not disposed (fixed); the probe does not read canvas-drawn text (documented in the task file); a doc comment past 80 columns (fixed). The second round was not needed: the fix changed only test support and is covered by the new control and all three sweeps.

**Known limits.** Canvas-drawn text is covered by pixel identity, not token scanning. Screens that were not swept (drawer, dialogs, toasts) are not covered.
