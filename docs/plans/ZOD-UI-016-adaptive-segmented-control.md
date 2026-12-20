# ZOD-UI-016: Adaptive Segmented Control Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see D10). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `ZodiannSegmentedControl` keeps every label readable at narrow widths and large text (2.0 at 320 dp): unchanged one-line look when labels fit, otherwise wrapped labels (at most two lines, word boundaries), otherwise a vertical stack.

**Architecture:** The state's `build` already measures labels with `TextPainter`. It gains one pure decision, `_chooseMode(...)`, run inside the existing `LayoutBuilder`, that returns `oneLine`, `wrapped` or `stacked` for the **whole control** (never per segment). `oneLine` keeps today's code path byte-for-byte. `wrapped` reuses the row with wrapping labels and a taller thumb. `stacked` lays the same segment widgets in a `Column`. The mode is recomputed on every build, so a change of width or text scale re-chooses it.

**Tech Stack:** Flutter 3.50.0 (pinned SDK called by path), `material_ui`, `flutter_test`, the ZOD-UI-015 golden harness.

**Spec:** `docs/development/shared-ui-design-system/ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md`; `design-reference/zodiann/MASTER.md` §6, §10, §14; NFR-C2.

## Global Constraints

- Branch `task/ZOD-UI-016-adaptive-segmented-control` from `main` @ `0df72ad`. Never commit to `main`; no force-push, no `--no-verify`, no signing bypass; no merge without explicit approval.
- Sequential, in this session. Run one package's tests at a time, with the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, and `dart` for `test/architecture`); rerun only what did not run after an interruption.
- Touch targets: every segment hit area at least 44 x 44 dp; at least 8 dp between targets in the stacked mode. The row's existing 2 px segment gap (slots touch) is unchanged in the row modes (ZOD-UI-006).
- Mode 1 must not change: the existing `states` and `focus` goldens of `ZodiannSegmentedControl` and the component sheet stay byte-identical.
- No new required public parameter; `tightSegments` and `expand` keep their meaning. No new public API: the mode enum is `@visibleForTesting` and not exported from `lib/shared_ui.dart`.
- Device work: the owner's physical phone only, no emulator; side-by-side `com.zodiann.app.devicetest` only (`aapt dump badging` first); never touch `com.zodiann.app`. Public repo: no device identifiers in files, commits or PR text (`-d <device id>`).
- No approval history in this plan or in `PROGRESS.md`.

## Decisions

- **D1 (one mode per control):** all segments switch together. A mixed row would break the equal-width look and make the selection thumb jump between shapes.
- **D2 (fit rule, "fits" means measured, not guessed).** Let `W = constraints.maxWidth - 2*frame` (the track frame, as now), `n` segments, `gaps = (n-1) * segmentGap`. Segment widths: `expand` (phone default): equal, `(W - gaps)/n`; not expanded: proportional to the natural width `natural(i)` (as today's `Flexible(flex: natural)`), which is the natural width itself when the sum fits. Content width of segment i is `w_i - 2*inset - icon part` (`icon part` = `iconSmall + segmentIconGap` when it has an icon).
  - `oneLine` when every `natural(i) <= w_i` (with a 0.01 epsilon) or the width is unbounded.
  - `wrapped` when, for every i, `TextPainter.minIntrinsicWidth <= content_i` (no word wider than the room, measured with the same line breaker that will lay it out) **and** the label laid out at `content_i` with `maxLines: 2` has `didExceedMaxLines == false`.
  - otherwise `stacked`, with content width `W - 2*inset - icon part`.
  - Measuring uses the same `textDirection`, `textScaler`, `locale` (`Localizations.maybeLocaleOf`) and style as the rendered `Text`. `W` and every content width are clamped to 0 (a 0-width parent goes to `stacked`). When `expand` and `(W - gaps)/n < 44` (the pressable's minimum slot) the row cannot fit, so the mode is `stacked`.
- **D2a (where the mode lives):** the mode is known only inside the existing `LayoutBuilder`, so **all geometry** (thumb height, track, `layoutHeight`, the outer height) is computed inside its builder; the stacked mode drops the fixed `SizedBox(height:)`. `Actions` stays above the `LayoutBuilder`; the state keeps `bool _vertical`, written in the builder (written during layout, read only at key-event time; no `setState` is needed), and `_SideAction` takes `bool Function() vertical`.
- **D2b (state survives a mode change):** each `ZodiannPressable` gets a per-value `GlobalKey` kept in state (`_slotKeys`, pruned beside `_thumbKeys`), so the Row-to-Column swap reparents the segments instead of remounting them; focus nodes, selection and the animated thumbs survive. The key goes on `ZodiannPressable`'s `key:` (verify it takes `super.key`); pruning never disposes a key still in the tree, and the live-change test asserts the pressable's `State` object is identical before and after the swap.
- **D3 (word boundaries):** wrapping uses Flutter's own line breaker, so "boundary" is what ICU allows (a space, and also after `/` or a hyphen). `minIntrinsicWidth` is the widest unbreakable chunk, so the check and the layout agree. No mid-word break is ever chosen when a stacked layout can avoid it.
- **D4 (the unavoidable case):** stacked labels use `maxLines: null`, `softWrap: true`, `overflow: clip`, so a legitimate three-line label is never ellipsized. Only a segment whose `minIntrinsicWidth` exceeds the stacked content width (one unbreakable chunk wider than the whole row) gets `maxLines: 2` with `TextOverflow.ellipsis`; the owner's spec tolerates truncation there, and the full label stays in semantics (`semanticLabel: segment.label`). Cost if wrong: an extreme label is clipped at 2 lines instead of breaking mid-word.
- **D5 (wrapped geometry):** one thumb height for every segment (as today): `thumb = max(oneLineThumb, tallestLabelBlock + 2*ZodiannSpace.s1)` where `oneLineThumb` is today's `max(32, line + 2*hairline)`. `layoutHeight = max(44, track)`; text is centred vertically in the thumb. Single-line segments in a wrapped row therefore sit centred in the taller thumb.
- **D6 (stacked geometry):** one track around a `Column` with `spacing: 8` (`ZodiannSpace.s2`). Each segment is a full-width thumb whose height is `max(44, ownBlock + 2*s1)`, so the thumb **is** the 44 dp hit area and the 8 dp gap is between targets. Reading order top to bottom follows the logical order in both directions. No mock exists for this mode; it uses the same track, thumb, selected/planned looks and tokens. (Open item O1: the owner may want to see it in the goldens/device check.)
- **D7 (keyboard):** in `oneLine`/`wrapped` Left/Right move focus as today; Up/Down go to the outer handler as today. In `stacked`, Up/Down move to the previous/next enabled segment (stop at the ends), and Left/Right go to the outer handler. `_SideAction` gains `vertical` (see D2a); the "consumesKey only when the outer handler would" logic is applied to whichever axis it does not own.
- **D8 (testing hook):** `@visibleForTesting enum ZodiannSegmentedMode { oneLine, wrapped, stacked }` in `zodiann_segmented_control.dart`; the build adds a zero-size `SizedBox.shrink(key: ValueKey<ZodiannSegmentedMode>(mode))` inside the `Stack`. Tests import `package:shared_ui/src/widgets/zodiann_segmented_control.dart`. The key changes no state of the segments.
- **D9 (what "truncated" means in tests):** helper `expectEveryLabelWhole(tester)` finds each segment `RenderParagraph` and asserts (a) `didExceedMaxLines == false`; (b) the laid-out text is the whole label: for a one-line label the paragraph's text width equals an unconstrained `TextPainter` width of the label within 0.5 dp (this, not `didExceedMaxLines`, catches a one-line ellipsis); for a multi-line label a scratch `TextPainter` (same style, scaler, locale) laid out at the paragraph's actual width with `maxLines: null` and no ellipsis has the same line count as the rendered paragraph; (c) `size.width >= minIntrinsicWidth` (no mid-word break); (d) at most 2 lines unless the mode is `stacked`; (e) `tester.takeException() == null`. Its RED proof: it must fail on the unmodified widget for the replaced 120 dp test and the 40 dp case (Task 1 Step 2).
- **D10 (execution):** sequential; the tasks edit one widget and its tests, and share its interface.

## Review Focus

1. **Labels that are all one long word, in Hebrew and English** (no spaces): must reach `stacked`, never `wrapped`; at the extreme, D4. Task 2 test.
2. **Live change of width or text scale** (rotate, system font change) with the control mounted: the mode is re-chosen, selection and focus survive, no stale thumb geometry. Task 2 test.
3. **Mixed lengths**: one long label among short ones moves the whole control to the next mode. Task 1 test.
4. **Planned (disabled) segment with the longest label, an icon segment, a single-segment control, `tightSegments`, `expand: false`, unbounded width, and a 0-width parent**: no exception, no overflow, planned stays inert and focus-skipped in every mode. Tasks 1 and 2 tests.
5. **Keyboard in the stacked mode and RTL**: Up/Down move focus without selecting; Left/Right do not move it; the stacked order and the wrapped row order are correct in Hebrew. Task 2 test.

## File Structure

| Path | Responsibility |
|---|---|
| `packages/shared_ui/lib/src/widgets/zodiann_segmented_control.dart` | Modify: `ZodiannSegmentedMode`, `_chooseMode`, wrapped and stacked layout, `_SideAction.vertical`, class doc |
| `packages/shared_ui/test/widgets/segmented_control_adaptive_test.dart` | Create: mode choice, whole labels, geometry, interaction per mode, live change |
| `packages/shared_ui/test/widgets/segmented_control_test.dart` | Modify: replace the "narrow parent ellipsizes" test (line ~633) with the new behavior; keep all others |
| `packages/shared_ui/test/goldens/specs/inputs_specs.dart` | Modify: add `wrapped` and `stacked` cases to `segmentedControlSpec` |
| `packages/shared_ui/test/goldens/images/ZodiannSegmentedControl/*`, `MANIFEST.sha256`, `UPDATES.md` | Add 8 PNGs (2 cases x 4 combos), manifest, log entry, via `tool/goldens/update.dart` only |
| `docs/development/...ZOD-UI-016...md`, `TASKS.md`, `docs/PROGRESS.md`, this plan | Status, notes, verification record |

## Task 1: Mode choice and the wrapped layout

**Files:** modify `zodiann_segmented_control.dart`; create `segmented_control_adaptive_test.dart`.

**Interfaces:**
- Produces: `enum ZodiannSegmentedMode { oneLine, wrapped, stacked }` (`@visibleForTesting`; the `stacked` value exists but Task 1's `_chooseMode` returns only `oneLine` or `wrapped`); the marker `ValueKey<ZodiannSegmentedMode>`; test helpers `pumpControl(tester, {segments, value, width, scale, rtl, expand, tight})` and `expectEveryLabelWhole(tester)` (D9).
- Consumes: existing `pumpInApp`, `loadBundledFonts`.

- [ ] **Step 0: Measure.** With a scratch widget test (not committed) print the chosen mode, using the draft `_chooseMode`, for every real control label set (language `System/English/עברית`; theme; date order; mode `Numbers/Dates/Date and time`; size; step `Hour/Day/Week`; the wheel mode bar) x EN/HE x scale {1.0, 1.5, 2.0} x width {320, 390, 411}. Record the table in this plan under "Measured mode table"; the tests below and the two golden cases take their sets and expected modes from it. If no real set wraps at 320/1.5 or reaches stacked at 320/2.0, say so and use a named synthetic label set for that case only.
- [ ] **Step 1: Write failing tests** (only `oneLine` and `wrapped` ones; every test whose expected mode is `stacked` is in Task 2):
  - `'oneLine at 390 dp and scale 1.0 for every real control'` (sets from the table; `maxLines == 1`, `softWrap == false`, ellipsis kept).
  - `'oneLine tree is unchanged'`: in `oneLine` the control, track and thumb rects equal the pre-change values asserted in `segmented_control_test.dart` (width, 44 layout / 40 track) and the only added node is the `SizedBox.shrink` marker.
  - `'oneLine at 411 dp and scale 1.1 shows "Date and time" whole'`.
  - `'wrapped when every word fits its segment'` for the cell(s) the table marks `wrapped` (mode key + `expectEveryLabelWhole`), EN and HE.
  - `'a longer label moves the whole control to the next mode'` (Review Focus 3, at the wrapped boundary).
  - `'planned longest label, icon segment, single segment, tightSegments, expand false, unbounded width'` (Review Focus 4): no exception, mode asserted, planned inert.
- [ ] **Step 2: Run** `flutter test test/widgets/segmented_control_adaptive_test.dart` in `packages/shared_ui`. Expected: the wrapped and marker tests FAIL; the `oneLine` ones that only read the marker FAIL too. Also run `expectEveryLabelWhole` once against the unmodified widget at a 120 dp parent to confirm it fails ("ellipsized") — proof the helper detects the old defect.
- [ ] **Step 3: Implement** the enum, `_chooseMode` (D2, D2a; returns `oneLine` or `wrapped`), the marker, `_slotKeys` (D2b) and the wrapped layout (D5; labels `softWrap: true`, `maxLines: 2`, centred). `oneLine` keeps `maxLines: 1, softWrap: false, ellipsis`. A case that would be `stacked` temporarily uses `wrapped`; Task 2 adds the branch.
- [ ] **Step 4: Run** the new file plus `segmented_control_test.dart` and `segmented_control_sheet_test.dart` (the old 'narrow parent ellipsizes' test at `segmented_control_test.dart:633` is marked `skip: 'replaced by ZOD-UI-016 Task 2'` in Task 1 and replaced in Task 2). Expected: PASS (one test skipped).
- [ ] **Step 5: Commit** `feat(ZOD-UI-016): choose a layout mode and wrap labels at large text`.

## Task 2: The stacked mode, keyboard and live change

**Files:** modify `zodiann_segmented_control.dart`, the new test file.

**Interfaces:** consumes Task 1's `_chooseMode` and marker; produces `_SideAction(..., vertical: bool Function())`.

- [ ] **Step 1: Write failing tests**: every test whose expected mode is `stacked` (the table's stacked cells in EN and HE; the one-long-word set for Review Focus 1; the D4 40 dp case `'a word wider than the row truncates only that chunk'`; `'a three-line stacked label is not ellipsized'`); and `'every real control set shows whole labels at every scale, width and language'`: loop each real set x scale {1.0, 1.5, 2.0} x width {320, 390} x EN/HE asserting `mode == table[cell]` (the Task 1 Step 0 table) and `expectEveryLabelWhole`; in `segmented_control_test.dart` delete the skipped `'a narrow parent ellipsizes on one line and does not overflow'` and add (120 dp, stacked) with `'a narrow parent shows whole labels instead of ellipsizing'`; and `'stacked slots are at least 44 x 44 and 8 dp apart'` (rects of the segment pressables, top to bottom, width = track inner width); `'stacked order is top to bottom in LTR and RTL'`; `'Up and Down move focus between enabled segments and skip the planned one, Left and Right do not'`; `'tap selects in every mode'`, `'the planned segment is inert in every mode'`; `'selected look is kept in the stacked mode'` (thumb is the filled `surface3` box with the accent ring, as in `oneLine`); `'wrapped hit areas are at least 44 high'`; `'width or scale change re-chooses the mode and keeps focus and selection'` (pump 390/1.0 -> `oneLine`, then 320/2.0 -> `stacked`, then back; `FocusManager.instance.primaryFocus` is the same node throughout, the selected value unchanged); `'the wrapped RTL row is mirrored'`.
- [ ] **Step 2: Run** the new file. Expected: FAIL (no stacked layout; Up/Down not handled).
- [ ] **Step 3: Implement** the `Column` layout per D6 reusing `segment(...)` (so keys, focus nodes and the ring layer work unchanged), segment thumb height per D6, and `_SideAction.vertical` per D7.
- [ ] **Step 4: Run** the new file and `segmented_control_test.dart`, `segmented_control_sheet_test.dart`. Expected: all PASS.
- [ ] **Step 5: Commit** `feat(ZOD-UI-016): stack the segments when wrapping cannot show every label`.

## Task 3: Golden specs

**Files:** modify `inputs_specs.dart`; generated goldens, manifest, log.

- [ ] **Step 1:** add cases `wrapped` and `stacked` to `segmentedControlSpec` (`GoldenCase` has only `size`, so each `build` wraps its control in a `MediaQuery` with the text scaler and a fixed-width box); the label sets and scales are the ones the measured table names for those modes (copy from `GoldenCopy` l10n where a key fits). The existing `states` and `focus` cases are not touched. Run `golden_coverage_guard_test.dart` and the runner: Expected FAIL (missing goldens).
- [ ] **Step 2:** generate only these through `dart run tool/goldens/update.dart --reason "ZOD-UI-016 wrapped and stacked cases" --only ZodiannSegmentedControl --flutter <pinned flutter.bat>` run in `packages/shared_ui` (Windows host, see `docs/ui-goldens.md`; the `states` and `focus` goldens must report no change).
- [ ] **Step 3:** inspect the 8 new PNGs visually (dark/light, EN/HE: RTL mirrored, no clipping, dark != light, en != he). Run the `shared_ui` golden tests and `dart test test/architecture` (manifest). Expected PASS; `git status` shows only added PNGs, manifest and log.
- [ ] **Step 4: Commit** `test(ZOD-UI-016): add golden specs for the wrapped and stacked modes`.

## Task 4: Regression across consumers

- [ ] **Step 1:** the grep for `ellips|maxLines|TextOverflow` over all `test/` directories finds one segmented-control assertion (the replaced test). Re-run it and confirm nothing else asserts the old behavior.
- [ ] **Step 2:** run, one package at a time, the full tests of `packages/shared_ui`, `packages/feature_wheel`, `packages/feature_square`, `apps/astro_mobile` and `dart test test/architecture` at the root; `dart format --set-exit-if-changed` and `flutter analyze` on the changed packages. Expected: PASS. A golden elsewhere that held an ellipsized control is expected to change only through the update tool, with a log entry, and is ledgered; a test is never loosened.
- [ ] **Step 3:** add `'step control shows every label whole at 320 dp and text scale 2.0 (en, he)'` to `packages/feature_wheel/test/time/wheel_step_control_fidelity_test.dart` and `'mode bar shows every label whole at 320 dp and text scale 2.0 (en, he)'` to `packages/feature_wheel/test/wheel_drag_mode_bar_fidelity_test.dart`, reusing each file's existing pump setup (provider scope included) and a private copy of the whole-label check (D9 a to e, about 20 lines), because a package cannot import another package's `test/`. These are regression pins for ZOD-WHL-015/020/025; their RED proof is the Task 1 and 2 tests (the same control). Expected: PASS.
- [ ] **Step 4: Commit** `test(ZOD-UI-016): pin whole labels in the wheel controls at large text`.

## Task 5: Documentation and verification

- [ ] **Step 1:** whole-branch independent review by a fresh reviewer (`requesting-code-review`); fix Critical and Important findings test-first.
- [ ] **Step 2:** Device check on the owner's phone (Galaxy A51, density 540 ~ 320 dp, text 2.0, EN and HE): throwaway preview (not committed) with the real control sets, side-by-side `com.zodiann.app.devicetest` build (`flutter build apk --debug -PzodiannDeviceTest=true`, `aapt dump badging` shows that package before `adb install`), screenshots, then restore font scale, density and locale. Record results without device identifiers; do not claim iOS, tablet or screen-reader verification.
- [ ] **Step 3:** set the task Status and TASKS.md row to Done, tick the criteria with evidence, update `PROGRESS.md` (verification commands, results, commit) and the UI-006 doc comment text in the class doc ("In a narrower parent labels ellipsize on one line" replaced by the three modes). Commit `docs(ZOD-UI-016): record the implementation and verification`; push; open the PR; add the PR link in a follow-up commit.

## Measured mode table

Measured on the implementation (real fonts, `pumpControl` in `segmented_control_adaptive_test.dart`; the table describes the result and is not pinned by a test: `every real control set` checks each cell against a mode worked out from the requirements, see "Improvement pass"). Per width, the modes at text scale 1.0 / 1.5 / 2.0: **1** one line, **W** wrapped, **S** stacked. Every cell also passes the whole-label check (no ellipsis, no mid-word break).

| Control set | Lang | 320 dp | 390 dp | 411 dp |
|---|---|---|---|---|
| Language (System / English / עברית) | EN | 1/1/S | 1/1/1 | 1/1/1 |
| | HE | 1/1/S | 1/1/1 | 1/1/1 |
| Theme (System / Dark / Light) | EN | 1/1/S | 1/1/1 | 1/1/1 |
| | HE | 1/1/1 | 1/1/1 | 1/1/1 |
| Date order (Day/month, Month/day) | EN | 1/1/S | 1/1/1 | 1/1/1 |
| | HE | 1/1/1 | 1/1/1 | 1/1/1 |
| Square mode (Numbers / Dates / Date and time) | EN | W/S/S | 1/W/S | 1/W/S |
| | HE | 1/W/S | 1/1/W | 1/1/W |
| Square size (9x9 .. 21x21, Custom; tight) | EN | 1/S/S | 1/S/S | 1/1/S |
| | HE | 1/S/S | 1/1/S | 1/1/S |
| Wheel step (Hour / Day / Week / 30 days; tight) | EN | 1/W/W | 1/1/W | 1/1/W |
| | HE | 1/1/1 | 1/1/1 | 1/1/1 |
| Wheel mode bar (2 segments with icons) | EN | 1/W/W | 1/1/W | 1/1/W |
| | HE | 1/1/W | 1/1/1 | 1/1/1 |

Notes: measured again after the device finding (see "Device finding"): a word is now measured without a width limit, so labels the first measurement called wrapped but that broke mid-word ("Numbers" in three segments, "System" at 2.0) are stacked. Stacked is reached by Language (EN and HE), Theme (EN) and Date order (EN) at 2.0 and 320 dp; by Square mode at 320 dp from 1.5 (EN) or 2.0 (EN, HE) and at 2.0 on 390 and 411 dp (EN); and by Square size at 1.5 and 2.0 on 320 dp, at 1.5 on 390 dp (EN) and at 2.0 on 390 and 411 dp. The Settings controls (language, theme, date order) are not built yet; their rows use the labels from the device check (`System`, `Day/month`, `Date and time`) and must be re-measured in ZOD-SET-002 to 004. The mode bar is measured at the full row width although it sits in a panel head beside a hint; the panel head only narrows it further.

## Implementation notes

- **Ruling (Task 1):** the old test `tight false in a 254 px row: "30 days" is cut` documented the removed ellipsis. It was replaced by `"30 days" wraps at its space` (wrapped, two lines, not cut), and its tight twin keeps asserting one line. Nothing was loosened.
- **Ruling (Task 2, revised in the fix pass):** `ZodiannSegmentedMode` is hidden from `shared_ui.dart` (`export ... hide ZodiannSegmentedMode`); the tests import it from `src/`. No public API or parameter was added.
- **Ruling (D2, fix pass):** the 44 dp minimum-slot rule (a segment narrower than 44 means `stacked`) applies in the non-expanded row as well: it triggers only when proportional shrinking pushes a segment under 44, where the row cannot keep a 44 dp hit area.
- **Ruling (Task 2):** the Settings label sets are test fixtures until ZOD-SET-002 to 004 define them (see the table notes).
- **Ruling (Task 3):** the `wrapped` golden cell has no horizontal padding, so the 320 dp measured modes apply; the `stacked` cell keeps 8 dp padding (304 dp), which stacks the Mode control in Hebrew too.
- **Ruling (Task 4):** the whole-label check for the wheel controls is one shared support file in `feature_wheel/test/support/whole_labels.dart`, not two private copies.
- **Defect found by the full run (fix `d923070`):** `app_shell_test` and `storage_failure_nfr_r1_test` timed out in `pumpAndSettle`. The panel head lays the mode bar out more than once per frame with different constraints, so the thumb `AnimatedContainer` retargeted its `height` each time and never finished. The height now sits in a `SizedBox` outside the animated box. Test: `the mode bar settles at ...` in `wheel_drag_mode_bar_fidelity_test.dart`, RED with the animated height (timeout), GREEN with the fix.
- **Visual review of the first goldens:** the stacked column reads as the same track, thumb and accent ring as the row (selected thumb filled with the ring, unselected transparent). The wrapped Hebrew row mirrors correctly. One finding was fixed in the spec cell, not in the widget: the first wrapped cell had 8 dp side padding, which pushed the Mode control to stacked and hid the wrapped look.

## Final review (independent, whole branch)

Verdict: approve with fixes, no Critical. Important findings I1 to I6 were test gaps and were all closed test-first in one pass (the new tests passed without a widget change, so no defect was hiding there): a 0 and a 20 dp parent (expand and not) stack without an exception; the mixed icons/single/tight/unexpanded test now asserts the mode of each case; tap and planned-inert in every mode; keys reach an outer handler on the axis the control does not own (row hands Up/Down on, stack hands Left/Right on) with a probe `Actions`; wrapped Hebrew row (Left is the next one on screen) and Hebrew stack (Up/Down in reading order); live width-only and scale-only changes keep every slot's `State`, the focus node and the ring layer. Minor findings fixed: the enum hidden from the barrel, the class doc names Up/Down in the stacked mode, the 44 dp rule recorded above.

Deferred minors, first pass: (3) repeated measurement, (4) the long build method, (6, in part) the `_expected` table as a snapshot, (7) arrow keys unable to leave a stack: all four were fixed afterwards, see "Improvement pass". Still deferred: (6, rest) the whole-label helper re-lays out its own `TextPainter` and the feature_wheel copy only checks at most two lines; (8) the untracked throwaway preview must not be committed.

## Improvement pass (the four deferred minors)

Each finding: test first, watched failing for the right reason, smallest fix, mutation check.

1. **Keyboard focus escape (D7).** Actual issue: in the stacked mode `_SideAction` owned Up and Down at every position, so Up on the first and Down on the last segment were swallowed. Fix: a stack hands the key to the outer handler when there is no enabled neighbour in that direction (`_neighbour`); a row still stops at its ends. Tests `keyboard focus enters, moves within and leaves the control`: Down enters at the top, Up/Down move (skipping a planned segment), both ends leave, one enabled segment, Hebrew, Tab, an outer handler sees only the end keys, a row keeps stopping. Four of them failed before the fix (focus stayed on the end segment), the row and Tab pins passed.
2. **Repeated measurement.** Actual issue: every build, and every LayoutBuilder pass, laid every label out again several times (`natural` alone ran per segment in `chooseMode`, `rowWidths` and the row). Fix: `SegmentLabelMeasurer` keeps one answer per (label, room, line limit); `use(...)` drops all answers when the style, direction, text scale or locale change; a system-fonts change drops them too; at most 256 answers. Tests (`segmented_control_measurement_test.dart`): the measurer unit behaviour, and in the control that an identical rebuild, focus moves and a new width measure nothing, while a new scale, label, direction/script, locale and a system font change measure again. Mutations (no cache, no invalidation on input change, no font listener, no bound) each fail tests.
3. **Long build method.** Actual issue: one ~390-line `build` with local closures. Refactor, no behaviour change (the suite, goldens included, is the net): `build` reads the theme and measurer and hands over to `_layout`, which picks the mode and calls `_stack` or `_row`; `_segment`, `_rowSlot`, `_stackedSegment`, `_track` are methods; the arithmetic is a private `_Metrics` class over the measurer; `_Look` carries the theme values.
4. **Test oracle.** Actual issue: the table was recorded from the implementation, so a wrong rule that reproduced it passed. Now: (a) `requiredMode` works the expected mode out from the rendered text and the stated rules (equal segments after a 4 dp frame and 2 dp gaps, 12/4 dp padding, 44 dp, two lines), never from the control's own measuring, for 126 real-set cells; (b) a monotonicity property per set and language (less room never relaxes the mode); (c) the one-line anchor at 390 and 411 dp, scale 1.0; (d) hand-calculated boundaries at the exact dp where a mode changes (one line, tight padding, longest word, third line, 44 dp). Mutating the 44 dp rule to 40, the frame, the gap or the line limit each fails tests; the 44 dp mutation was caught only by the boundary test. `requiredMode` states the same rule as the control, written independently from rendered facts; the boundary tests carry the numbers.

## Device finding (Galaxy A51, 320 dp, text scale 2.0)

The first run of the preview on the phone showed "System" broken into "Syste" and "m" in the theme control, a mode the tests had called wrapped. Cause: in a room narrower than a word, the engine reports `minIntrinsicWidth` as the width of the pieces it broke the word into (22.9 dp for "System", unbroken 88.2 dp), so the control believed the word fitted. The host engine does the same, and the test oracle read the same value, so tests and implementation agreed with each other and were both wrong; the first golden of the wrapped case had captured "Number/s" and had been accepted at its visual review. Fix: the longest word comes from a layout without a width limit (`SegmentLabelMeasurer.of`), and the oracle and the whole-label helper do the same. 18 tests fail without the fix. The two `wrapped` goldens were regenerated (the mode control now stacks, the step control still wraps), nothing else changed. The measured table above was redone.

## Self-review

- Spec coverage: criteria 1 (Task 1 oneLine tests + untouched goldens, Task 3), 2 (Task 2 all-cells loop), 3 (Tasks 1, 2), 4 (Task 2), 5 (Task 2), 6 (Tasks 2, 3), 7 (Task 4), 8 (Task 5). Docs notes on ZOD-UI-006/WHL-015/WHL-020 were done in PR #151.
- Open items for the owner: **O1** the stacked look (44 high full-width thumbs, 8 dp apart) has no mock, so it is shown in the goldens and on the device before merge; **O2** D4 (two-line ellipsis for a single chunk wider than the whole row).

## Plan review

### Round 1 (plan-reviewer)

Verdict: approve after corrections. Critical: C1 (Task 1 left red tests; applied: Task 1 returns only oneLine/wrapped, every stacked test moved to Task 2), C2 (mode known only inside LayoutBuilder; applied: D2a). Important: I1 (remount loses focus; applied: D2b, per-value GlobalKey on each pressable), I2 (expected modes not concrete; applied: Task 1 Step 0 measured table, goldens take their sets from it), I3 (ellipsis not detected; applied: D9), I4 (maxLines 2 on all stacked labels; applied: D4), I5 (oneLine tree invariance; applied: Task 1 test), I6 (Task 4 file names; applied). Minor M1 to M4 applied (D2, Task 3); M5 is this section. Needs user decision: none.

### Round 2 (plan-reviewer, focused on the revision)

Verdict: approve after corrections. Important: I7 (Task 1 old 120 dp test; applied: skipped in Task 1, replaced in Task 2), I8 (whole-label formula wrong for multi-line labels; applied: D9(b) split), I9 (all-cells loop missing; applied: Task 2 loop test, coverage lines), I10 (helper not importable from feature_wheel; applied: private copy). Minor M6 to M10 applied. Needs user decision: none. No third round (two-round limit); no findings remain open.
