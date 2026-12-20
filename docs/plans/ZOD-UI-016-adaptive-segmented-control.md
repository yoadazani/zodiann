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
- **D3 (word boundaries):** wrapping uses Flutter's own line breaker, so "boundary" is what ICU allows (a space, and also after `/` or a hyphen). `minIntrinsicWidth` is the widest unbreakable chunk, so the check and the layout agree. No mid-word break is ever chosen when a stacked layout can avoid it.
- **D4 (the unavoidable case):** a single unbreakable chunk wider than the whole stacked row. Rule: the stacked label keeps `TextOverflow.ellipsis` with `maxLines: 2` for that chunk only (the owner's spec allows truncation here), and the full label stays in semantics (it already does: `semanticLabel: segment.label`). This is the only path that can ellipsize. Cost if wrong: an extreme label is clipped at 2 lines instead of breaking mid-word.
- **D5 (wrapped geometry):** one thumb height for every segment (as today): `thumb = max(oneLineThumb, tallestLabelBlock + 2*ZodiannSpace.s1)` where `oneLineThumb` is today's `max(32, line + 2*hairline)`. `layoutHeight = max(44, track)`; text is centred vertically in the thumb. Single-line segments in a wrapped row therefore sit centred in the taller thumb.
- **D6 (stacked geometry):** one track around a `Column` with `spacing: 8` (`ZodiannSpace.s2`). Each segment is a full-width thumb whose height is `max(44, ownBlock + 2*s1)`, so the thumb **is** the 44 dp hit area and the 8 dp gap is between targets. Reading order top to bottom follows the logical order in both directions. No mock exists for this mode; it uses the same track, thumb, selected/planned looks and tokens. (Open item O1: the owner may want to see it in the goldens/device check.)
- **D7 (keyboard):** in `oneLine`/`wrapped` Left/Right move focus as today; Up/Down go to the outer handler as today. In `stacked`, Up/Down move to the previous/next enabled segment (stop at the ends), and Left/Right go to the outer handler. `_SideAction` gains a `vertical` flag; the "consumesKey only when the outer handler would" logic is applied to whichever axis it does not own.
- **D8 (testing hook):** `@visibleForTesting enum ZodiannSegmentedMode { oneLine, wrapped, stacked }` in `zodiann_segmented_control.dart`; the build adds a zero-size `SizedBox.shrink(key: ValueKey<ZodiannSegmentedMode>(mode))` inside the `Stack`. Tests import `package:shared_ui/src/widgets/zodiann_segmented_control.dart`. The key changes no state of the segments.
- **D9 (what "truncated" means in tests):** a shared helper `expectEveryLabelWhole(tester)` finds each segment `RenderParagraph` and asserts `didExceedMaxLines == false`, `size.width >= minIntrinsicWidth` of its text (no mid-word break), and `computeLineMetrics().length <= 2` unless the mode is `stacked`, plus `tester.takeException() == null` (no overflow). It lives in the new test file.
- **D10 (execution):** sequential; the tasks edit one widget and its tests, and share its interface.

## Review Focus

1. **Labels that are all one long word, in Hebrew and English** (no spaces): must reach `stacked`, never `wrapped`; at the extreme, D4. Task 1 test.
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

**Files:** modify `zodiann_segmented_control.dart`; create `segmented_control_adaptive_test.dart`; modify `segmented_control_test.dart`.

**Interfaces:**
- Produces: `enum ZodiannSegmentedMode { oneLine, wrapped, stacked }` (`@visibleForTesting`); a marker `ValueKey<ZodiannSegmentedMode>` in the tree; test helpers `pumpControl(tester, {segments, value, width, scale, rtl, expand, tight})` and `expectEveryLabelWhole(tester)` in the new test file.
- Consumes: existing `pumpInApp`, `loadBundledFonts` support.

- [ ] **Step 1: Write failing tests** in `segmented_control_adaptive_test.dart`, name and assertion each:
  - `'oneLine at 390 dp and scale 1.0 for every real control'`: the label sets of the language (`System/English/עברית`), date order, mode (`Numbers/Dates/Date and time`), size and step-size (`Hour/Day/Week`) controls render in `oneLine`; no label touched; `maxLines == 1`.
  - `'oneLine at 411 dp and scale 1.1 shows "Date and time" whole'`.
  - `'wrapped at 320 dp and scale 1.5 when every word fits'` (assert the mode key and `expectEveryLabelWhole`).
  - `'stacked at 320 dp and scale 2.0 when a word exceeds its segment'` for the language, mode and step-size sets, EN and HE (a loop over scale `[1.0, 1.5, 2.0]` x width `[320, 390]` x EN/HE asserting `expectEveryLabelWhole` for all and the exact mode for the listed corner cases).
  - `'one long label moves the whole control'` (Review Focus 3) and `'a label that is one long word never wraps'` (Review Focus 1, EN and HE strings of 24 letters without a space) -> `stacked`.
  - `'a word wider than the row truncates only that chunk'` (D4): 40 dp wide parent, `takeException() == null`, overflow `ellipsis`, `maxLines 2`.
  - `'unbounded width and a 0-width parent do not throw'`, `'planned longest label, icon segment, single segment, tightSegments, expand false'` (Review Focus 4): no exception, mode asserted, planned `onPressed` null.
  - In `segmented_control_test.dart`, replace `'a narrow parent ellipsizes on one line and does not overflow'` with `'a narrow parent wraps its labels instead of ellipsizing'` (120 dp parent: mode is not `oneLine`, `expectEveryLabelWhole` passes).
- [ ] **Step 2: Run** `flutter test test/widgets/segmented_control_adaptive_test.dart test/widgets/segmented_control_test.dart` in `packages/shared_ui`. Expected: the new tests FAIL (no mode key found / ellipsized); existing tests pass except the replaced one.
- [ ] **Step 3: Implement** `ZodiannSegmentedMode`, `_chooseMode(BoxConstraints, ...) -> ZodiannSegmentedMode` per D2, the marker, and the wrapped layout per D5 (labels `softWrap: true`, `maxLines: 2`, `TextAlign.center`; `oneLine` keeps `maxLines: 1, softWrap: false, ellipsis` untouched). For `stacked` in this task render the same row path is not allowed to ship: implement the `Column` in Task 2; until then `_chooseMode` is tested only through the wrapped/oneLine cases and the stacked expectations stay red.
- [ ] **Step 4: Run the same command.** Expected: all `oneLine` and `wrapped` tests PASS; the `stacked`-dependent tests still fail (Task 2).
- [ ] **Step 5: Commit** `feat(ZOD-UI-016): choose a layout mode and wrap labels at large text`.

## Task 2: The stacked mode, keyboard and live change

**Files:** modify `zodiann_segmented_control.dart`, the new test file.

**Interfaces:** consumes Task 1's `_chooseMode` and marker; produces `_SideAction(..., vertical: bool)`.

- [ ] **Step 1: Write failing tests**: `'stacked slots are at least 44 x 44 and 8 dp apart'` (rects of the segment pressables, top to bottom, width = track inner width); `'stacked order is top to bottom in LTR and RTL'`; `'Up and Down move focus between enabled segments and skip the planned one, Left and Right do not'`; `'tap selects in every mode'`, `'the planned segment is inert in every mode'`; `'selected look is kept in the stacked mode'` (thumb is the filled `surface3` box with the accent ring, as in `oneLine`); `'wrapped hit areas are at least 44 high'`; `'width or scale change re-chooses the mode and keeps focus and selection'` (pump 390/1.0 -> `oneLine`, then 320/2.0 -> `stacked`, then back; `FocusNode` of the focused segment unchanged); `'the wrapped RTL row is mirrored'`.
- [ ] **Step 2: Run** the new file. Expected: FAIL (no stacked layout; Up/Down not handled).
- [ ] **Step 3: Implement** the `Column` layout per D6 reusing `segment(...)` (so keys, focus nodes and the ring layer work unchanged), segment thumb height per D6, and `_SideAction.vertical` per D7.
- [ ] **Step 4: Run** the new file and `segmented_control_test.dart`, `segmented_control_sheet_test.dart`. Expected: all PASS.
- [ ] **Step 5: Commit** `feat(ZOD-UI-016): stack the segments when wrapping cannot show every label`.

## Task 3: Golden specs

**Files:** modify `inputs_specs.dart`; generated goldens, manifest, log.

- [ ] **Step 1:** add cases `wrapped` (320 wide, text scale 1.5) and `stacked` (320 wide, text scale 2.0) to `segmentedControlSpec`, built with `MediaQuery` text scaler and a width-constrained box, using the real control labels (copy from `GoldenCopy` l10n where a key fits, otherwise the fixture file's strings). Run `golden_coverage_guard_test.dart` and the runner: Expected FAIL (missing goldens).
- [ ] **Step 2:** generate only these through `dart run tool/goldens/update.dart --reason "ZOD-UI-016 wrapped and stacked cases" --only ZodiannSegmentedControl` (Windows host; the `states` and `focus` goldens must report no change).
- [ ] **Step 3:** inspect the 8 new PNGs visually (dark/light, EN/HE: RTL mirrored, no clipping, dark != light, en != he). Run the `shared_ui` golden tests and `dart test test/architecture` (manifest). Expected PASS; `git status` shows only added PNGs, manifest and log.
- [ ] **Step 4: Commit** `test(ZOD-UI-016): add golden specs for the wrapped and stacked modes`.

## Task 4: Regression across consumers

- [ ] **Step 1:** `grep -rn -i "ellips\|maxLines" ` over the tests of `feature_wheel`, `feature_square`, `astro_mobile` for assertions that recorded the old ellipsis; list them in the ledger.
- [ ] **Step 2:** run, one package at a time, the full tests of `packages/shared_ui`, `packages/feature_wheel`, `packages/feature_square`, `apps/astro_mobile` (Settings), and `dart test test/architecture` at the root; `flutter analyze` / `dart format --set-exit-if-changed` on the changed files. Expected: all PASS; any test that asserted ellipsis at 320/2.0 is updated to the new behavior with a one-line reason (a ledgered ruling), never loosened.
- [ ] **Step 3:** add one widget test each for `wheel_step_control` and `wheel_drag_mode_bar` at 320 dp and text scale 2.0 (EN and HE) asserting whole labels (regression pin for ZOD-WHL-015/020/025; they exercise the same control, so their RED proof is the Task 1 and 2 tests, and they are recorded as regression pins, not as new-behavior tests). Run them: Expected PASS.
- [ ] **Step 4: Commit** `test(ZOD-UI-016): pin whole labels in the wheel controls at large text`.

## Task 5: Documentation and verification

- [ ] **Step 1:** whole-branch independent review by a fresh reviewer (`requesting-code-review`); fix Critical and Important findings test-first.
- [ ] **Step 2:** Device check on the owner's phone (Galaxy A51, density 540 ~ 320 dp, text 2.0, EN and HE): throwaway preview (not committed) with the real control sets, side-by-side `com.zodiann.app.devicetest` build (`flutter build apk --debug -PzodiannDeviceTest=true`, `aapt dump badging` shows that package before `adb install`), screenshots, then restore font scale, density and locale. Record results without device identifiers; do not claim iOS, tablet or screen-reader verification.
- [ ] **Step 3:** set the task Status and TASKS.md row to Done, tick the criteria with evidence, update `PROGRESS.md` (verification commands, results, commit) and the UI-006 doc comment text in the class doc ("In a narrower parent labels ellipsize on one line" replaced by the three modes). Commit `docs(ZOD-UI-016): record the implementation and verification`; push; open the PR; add the PR link in a follow-up commit.

## Self-review

- Spec coverage: criteria 1 (Task 1 oneLine tests + untouched goldens, Task 3), 2 (Tasks 1, 2 loops), 3 (Tasks 1, 2), 4 (Task 2), 5 (Task 2), 6 (Tasks 1, 2, 3), 7 (Task 4), 8 (Task 5). Docs notes on ZOD-UI-006/WHL-015/WHL-020 were done in PR #151.
- Open items for the owner: **O1** the stacked look (44 high full-width thumbs, 8 dp apart) has no mock, so it is shown in the goldens and on the device before merge; **O2** D4 (two-line ellipsis for a single chunk wider than the whole row).

## Plan review

(pending)
