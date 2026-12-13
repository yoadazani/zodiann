# ZOD-SQR-018 Square Legend Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (the default here) or superpowers:subagent-driven-development to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The legend below the square: six swatches with their names and angle lists, and one sentence saying how the angle is measured (SQ-22).

**Architecture:** One stateless widget, `SquareLegend`, in `feature_square`, placed inside the square panel under `SquareScroller`. Its swatches take fills, inks, marks and border bands from the functions the canvas already uses, so the legend cannot drift from the square. Copy is ten ARB keys taken verbatim from the design kit.

**Tech Stack:** Flutter 3.50.0 (pinned, FVM), `shared_ui` tokens and `ZodiannLocalizations`. No new dependency.

**Spec:** `docs/development/gann-square/ZOD-SQR-018-build-the-squares-legend.md`; `assets/zodiann-specification.md` SQ-11 to SQ-15, SQ-22, L-7; `design-reference/zodiann/MASTER.md` §8.2 "Legend"; `_source/kit.js` (`legendHTML`), `_source/kit.css` (`.legend`), `_source/square.html` (`.legend-wrap`); screens `02-square-of-nine_dates_desktop_en_dark.png`, `..._he_light.png`, `..._numbers_desktop_en_dark.png`.

## Global Constraints

- Six swatches in this order: Axes (+), Diagonals (×), Eighths, Center, Today, Selected. All six in **every** mode (the numbers screenshot shows Today).
- Copy is `kit.js` verbatim, English and Hebrew. Sentence case. No text literal in `Text` / `TextSpan`; marks come from `ZodiannGlyphs` through `squareHighlightMark`.
- No numeric dimension literal or colour literal outside the token files.
- The legend follows the screen's direction: right to left in Hebrew. Only the square itself is forced left to right (SQ-21).
- The legend describes `HighlightCategory`, not the saved `HighlightRule` list; a rule-driven legend belongs to ZOD-EXT-008. Nothing writes a label anywhere (ZOD-L10-007 note).
- Run the pinned SDK by path: `F="$HOME/fvm/versions/3.50.0/bin"`. Test one package at a time, `--concurrency=2`.

## Decisions

- **D1 Text.** Item text is `small` (13) in `text-2`; the axis, diagonal and eighth names are weight 500 in `text`; the Center, Today and Selected names stay `text-2` 400 (the kit bolds only the first three). The sentence is `label` at weight 400 (12) in `text-2`, like the swipe hint. The mark is `micro` (11) at weight 600 in the category's ink, full opacity.
- **D2 Swatch.** 22 × 22, radius 3. A category swatch is its fill plus its mark. Center, Today and Selected are `cell-fill` with the bands of `squareCellBorder`, each `squareBorderWidth` wide, band *i* with radius `max(ZodiannRadius.legendSwatch.topLeft.x − i × squareBorderWidth, 0)` (a CSS inset shadow).
- **D3 Text scale.** Names, lists and the sentence scale and wrap. The swatch and its mark are a fixed graphic (`TextScaler.noScaling`).
- **D4 Direction.** The axis and diagonal angle lists are wrapped in U+2066 … U+2069, as the kit isolates them (`.num`, L-7). The eighths phrase and the sentence are plain strings, as in the kit; in Hebrew the sentence's formula then reads right to left as in `..._he_light.png`. Task 4 checks that Flutter orders it the same way.
- **D5 Screen readers.** The swatches are excluded; each item is one node ("Axes, 0°, 90°, 180°, 270°").

## Review Focus

1. **Text at 200 % on a 390 px or 320 px phone:** items and the sentence wrap; nothing overflows (Task 3).
2. **Hebrew:** items start at the right, and each angle list still reads 0° to 270° (Task 3; sentence order in Task 4).
3. **Light theme:** every swatch takes porcelain tokens, the selected one as a dark line outside a white one (Task 3, both themes).
4. **Numbers mode**, where no cell is today: the Today swatch is still explained (Task 3 screen test).
5. **Screen reader:** hears each item as its name and angles, never the swatch's "plus" or "times" (Task 3).

---

### Task 1: Legend strings

**Files:**
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, and the generated `zodiann_localizations*.dart`
- Test: `packages/shared_ui/test/l10n/square_legend_copy_test.dart`

**Interfaces — produces** getters on `ZodiannLocalizations`:

| Getter | `kit.js` key |
|---|---|
| `squareLegendAxis` / `squareLegendAxisAngles` | `legendAxis` / `legendAxisV` |
| `squareLegendDiagonal` / `squareLegendDiagonalAngles` | `legendDiag` / `legendDiagV` |
| `squareLegendEighth` / `squareLegendEighthAngles` | `legendEighth` / `legendEighthV` |
| `squareLegendCenter`, `squareLegendToday`, `squareLegendSelected` | `legendCenter`, `legendToday`, `legendSel` |
| `squareLegendAngleRule` | `legendHow` |

`tagCenter` and `tagToday` are not reused: they are the tags' copy, with their own kit keys.

- [ ] **Step 1:** Write the test `kit.js agrees`, built as `square_axis_copy_test.dart`: for the ten pairs above, the kit has each key exactly twice (English first) and both getters equal it.
- [ ] **Step 2:** Run `cd packages/shared_ui && "$F/flutter" test test/l10n/square_legend_copy_test.dart`. Expected: compile failure, getters missing.
- [ ] **Step 3:** Add the keys to both ARB files (an `@key` description naming the kit key, ZOD-SQR-018 and SQ-22 in the English one), then `cd packages/shared_ui && "$F/flutter" gen-l10n`. No isolate characters in the ARB values.
- [ ] **Step 4:** Rerun. Expected: pass. `git status --short` shows the two ARB files, three generated files and the new test (besides this plan).
- [ ] **Step 5:** Commit `feat(ZOD-SQR-018): add the square legend's copy`.

### Task 2: Swatch size token

**Files:**
- Modify: `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (`ZodiannSize`)
- Test: `packages/shared_ui/test/theme/dimensions_test.dart`

**Interfaces — produces:** `ZodiannSize.legendSwatch = 22.0`. The radius is the existing `ZodiannRadius.legendSwatch`.

- [ ] **Step 1:** Write the test `the square legend's figures are the kit's (ZOD-SQR-018)`: add `'legendSwatch': (ZodiannSize.legendSwatch, 22)` to the sizes table, and assert on the source text:
  - `kit.css` has `.legend { display: flex; flex-wrap: wrap; gap: var(--s3) var(--s5); align-items: center; }`;
  - its `.legend .it` rule has `gap: var(--s2)` and `font-size: var(--fs-sm)`;
  - its `.legend .sw` rule has `width: 22px; height: 22px; border-radius: 3px` and `font-size: 11px; font-weight: 600`;
  - `square.html` has `.legend { gap: var(--s2) var(--s4); }`, `.sq-panel .legend-wrap { border-top: 1px solid var(--line-soft); margin-top: var(--s4); padding-top: var(--s4); }` and `.sq-panel .legend-wrap { margin-inline: var(--s4); }`.
- [ ] **Step 2:** Run `cd packages/shared_ui && "$F/flutter" test test/theme/dimensions_test.dart`. Expected: compile failure, `legendSwatch` undefined on `ZodiannSize`.
- [ ] **Step 3:** Add the token with a doc comment naming `kit.css` `.legend .sw`.
- [ ] **Step 4:** Rerun. Expected: pass.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-018): add the legend swatch size`.

### Task 3: `SquareLegend` and its place on the screen

**Files:**
- Create: `packages/feature_square/lib/src/legend/square_legend.dart`
- Modify: `packages/feature_square/lib/feature_square.dart` (export), `lib/src/square_screen.dart` (panel child and class doc)
- Test: `packages/feature_square/test/legend/square_legend_test.dart`, `test/square_screen_test.dart`

**Interfaces:**
- Consumes: the Task 1 getters; `ZodiannSize.legendSwatch`, `ZodiannRadius.legendSwatch`; `squareHighlightFill`, `squareHighlightInk`, `squareHighlightMark` (`canvas/square_highlight_style.dart`); `squareCellBorder`, `squareBorderWidth` (`canvas/square_border_layer.dart`); the `SquareColors` and `ZodiannSurfaces` theme extensions.
- Produces: `class SquareLegend extends StatelessWidget { const SquareLegend({super.key}); }`. Keys: `ValueKey('square-legend-$id')` for an item and `ValueKey('square-legend-$id-swatch')`, `id` in `axis`, `diagonal`, `eighth`, `center`, `today`, `selected`; `ValueKey('square-legend-rule')` for the sentence.

**Layout** (the widget owns everything from the panel's child edge):
- Top margin `s4`; on a phone (`ZodiannBreakpoint` of the view width) `s4` at both sides.
- A `hairline` top border in `line-soft`, then `s4` of padding inside it (16 below the line, as CSS).
- A `Wrap` of items, vertically centred: spacing `s5`, run spacing `s3`; on a phone `s4` and `s2`.
- An item: swatch, `s2`, then a `Flexible` `Wrap` (spacing `s2`) of the name and, for the first three, the angle text. The `Row` is `MainAxisSize.min`.
- `s3`, then the sentence.

- [ ] **Step 1:** Write `square_legend_test.dart`, pumped with `pumpSquare` (`support/square_harness.dart`), `setUpAll(loadCellFonts)`:
  - `six items in the kit's order`: at 1200 wide in English, the six item keys run left to right in the order above.
  - `Hebrew starts at the right`: they run right to left.
  - `swatches carry the design's colours` (graphite and porcelain): render each swatch and sample it, as `square_border_layer_test.dart` samples pixels. Expected values are named tokens, not the helpers: `axis` → `axis-fill` at (4, 4); `diagonal` → `diag-fill`; `eighth` → `eighth-fill`; `center` → `center` at (1, 11), `cell-fill` at (3, 11); `today` → `today`, then `cell-fill`; `selected` → `sel-outer` at (1, 11), `sel-inner` at (3, 11), `cell-fill` at (11, 11).
  - `marks`: the axis swatch holds `+` in `axis-ink`, the diagonal `×` in `diag-ink`, both 11 px weight 600; the other four swatches hold no text.
  - `text styles`: names per D1; angle texts in `text-2`; the sentence 12 / 400 / `text-2`.
  - `angle lists are isolated` (both languages): the axis and diagonal angle texts start with U+2066, end with U+2069 and contain the getter's value; the eighths text and the sentence equal their getters exactly.
  - `spacing`: desktop — 1 px top border in `line-soft`, items start 16 px below the line, item gap 20, sentence 12 below the items, the line 16 below the widget's top; in a 700 px `SizedBox` in a 1200 view (desktop breakpoint, items wrapped), run gap 12. At 390 — 16 px at both sides and item gaps 16 across, 8 down.
  - `200 percent text`: at 390 and at 320 wide (the legend inside a `SingleChildScrollView`, so only horizontal fit is tested), in both languages, `tester.takeException()` is null and every item and the sentence lie within the legend's width.
  - `screen readers`: each of the six items is one node whose label contains its name (and angles for the first three); no item label contains `+` or `×`. The sentence's label equals `squareLegendAngleRule` (its `×` is part of the formula).
  - `swatch geometry`: each swatch is `ZodiannSize.legendSwatch` square (22 × 22) with corner radius `ZodiannRadius.legendSwatch`, and `s2` from its text.
  - `the swatch is a fixed graphic`: at text scale 2 each swatch is still 22 × 22, and the `+` and `×` texts have `textScaler` `TextScaler.noScaling`.
- [ ] **Step 2:** Add to `square_screen_test.dart`, using its `_pump` and `_square`, and finding only by the `square-legend-*` keys (the legend's extent is its six items and the sentence):
  - `the legend is inside the square panel, below the square`: at desktop, tablet and phone sizes, its rect is within `_square` and its top is at or below the `SquareScroller`'s bottom.
  - `the legend shows all six in every mode`: numbers, dates and date and time each find the six item keys.
  - `the legend is right to left in Hebrew`, at desktop size: the axis item is right of the diagonal item.
- [ ] **Step 3:** Run `cd packages/feature_square && "$F/flutter" test test/legend test/square_screen_test.dart`. Expected: `square_legend_test.dart` fails to compile (`SquareLegend` undefined); the three new screen tests fail because the keys are not found.
- [ ] **Step 4:** Create the widget per Layout and D1 to D5. A private helper wraps a string in `String.fromCharCode(0x2066)` / `0x2069` (the wheel's helper is private to `feature_wheel`, and features do not import each other).
- [ ] **Step 5:** In `square_screen.dart`, make the panel's child a `Column(mainAxisSize: min, crossAxisAlignment: stretch)` of `SquareScroller(controller: _scroller)` and `const SquareLegend()`. The `GlobalKey`s stay on the panel; the legend is outside the scroller's left-to-right wrapper.
- [ ] **Step 6:** Run `cd packages/feature_square && "$F/flutter" test --concurrency=2`. Two existing tests in `square_screen_test.dart` depend on the panel's height and fail with the legend: in `tablet: a page that does not scroll`, change `c.setSize(9)` to `c.setSize(7)`; in `desktop: scrolled to the end, both panels taller than the square`, change `c.setSize(7)` to `c.setSize(5)`. Keep their assertions (`maxScrollExtent` 0; details taller than the square panel). Find the cause of any other failure before changing a test. Expected after that: pass.
- [ ] **Step 7:** Commit `feat(ZOD-SQR-018): show the legend below the square`.

### Task 4: Verification and records

- [ ] **Step 1:** From the root: `PATH="$F:$PATH" "$F/dart" run melos run lint` (exit 0); `"$F/dart" test test/architecture`; then `"$F/flutter" test --concurrency=2` in `packages/shared_ui` and in `apps/astro_mobile`. After any `pub get`, restore deleted generated l10n files with `git checkout -- packages/shared_ui/lib/l10n` only when the deletion is the only change there.
- [ ] **Step 2:** Visual check (criterion 1). With a temporary test (not committed), render the screen at 390, 834, 1194 and 1440 wide: dates in English graphite and Hebrew porcelain, numbers in English graphite. Compare the legend with the three screenshots: swatches, order, wrapping, gaps and, in Hebrew, the order of the angle lists and of the sentence's formula (`i ÷ k × 45°` from the left in the screenshot). If Flutter orders the sentence differently, add the smallest isolation that reproduces the screenshot, with a test, and record it.
- [ ] **Step 3:** Criterion 2: the sentence states SQ-11 (45° × i ÷ k; k the ring; i clockwise from the axis of cell 2, west of the center). Record the comparison in the task file.
- [ ] **Step 4:** If the physical phone is connected: `cd apps/astro_mobile && "$F/flutter" build apk --debug -PzodiannDeviceTest=true`, then `adb -s <device id> install -r` (only `com.zodiann.app.devicetest`). The language is saved at first launch and has no in-app switch, so before that launch set `adb -s <device id> shell cmd locale set-app-locales com.zodiann.app.devicetest --locales he`. Check the legend in portrait and scan the log for overflow. To check English, `adb -s <device id> shell pm clear com.zodiann.app.devicetest`, set the locale and relaunch; if that package already holds data, ask the owner before clearing it, and otherwise record the other language as not checked. If no phone is connected, record the device check as not done. No emulator; the installed production app is not touched.
- [ ] **Step 5:** Documentation: the task file (status, criterion ticks with evidence); `TASKS.md` status; a note on `ZOD-XLS-003` that its legend can reuse the `squareLegend*` keys and `squareCellBorder`; `PROGRESS.md` (plan path, decisions D1 to D5, verification with commands and commit, Git state). Commit `docs(ZOD-SQR-018): record the legend as done`.
- [ ] **Step 6:** Whole-branch review by a fresh reviewer (`requesting-code-review`), fix findings test-first, then push and open the PR.

## Out of scope

- The About screen's formula box, which only borrows the kit's `.legend` style.
- The Excel legend (ZOD-XLS-003) and user-defined highlight rules (ZOD-EXT-008).

## Execution

Sequential, in this session: four small steps that depend on each other, so subagents would add cost and no independence.

## Plan review

**Round 1: approve after corrections.** No Critical finding, no user decision.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Two existing screen tests fail once the legend adds height | Applied: Task 3 Step 6 names both and the size changes |
| I2 | Important | The "no `+` or `×`" semantics check also caught the sentence | Applied: scoped to the six items |
| I3 | Important | No test caught a wrong swatch size, radius or text scaling | Applied: two tests added |
| M1 to M7 | Minor | Command output and directories, expected red run, spacing cases, 320 px, radius from tokens | Applied |
| M8 | Minor | Setting the language for the device check | Applied differently: the owner is asked before `pm clear` only when the `.devicetest` package holds data |

**Round 2 (focused): approve.** No Critical or Important finding. Minors N1 (the 200 % test scrolls vertically), N2 (screen tests find by key) and N3 (device-check wording) applied.

**Open items:** none.
