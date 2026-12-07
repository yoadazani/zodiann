# ZOD-WHL-015 Time panel: step-size segmented control: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The Time panel has a "Step" selector (Hour / Day / Week / 30 days, Day by default), and the wheel state can move its moment by one selected step, which ZOD-WHL-016 and 017 will call.

**Architecture:** `WheelState` gains `step`; `WheelController` gains `setStep` and `stepBy`. A standalone `WheelStepControl` (label plus `ZodiannSegmentedControl`) reads and sets it; ZOD-WHL-025 places it. `ZodiannSegmentedControl` gains an opt-in tight padding so four segments fit a 320 px phone.

**Tech Stack:** Flutter, `flutter_riverpod`, `shared_ui` (`ZodiannSegmentedControl`, `ZodiannLocalizations`). No new dependency.

**Spec:** `assets/zodiann-specification.md` WH-11; `design-reference/zodiann/MASTER.md` §7.3 "Time panel"; `_source/wheel.html` (the `.seg.steps` row and its phone rule), `_source/kit.js` (`step`, `hour`, `day`, `week`, `d30`); `screens/01-zodiac-wheel_desktop_{en,he}_dark.png`; task file `docs/development/zodiac-wheel/ZOD-WHL-015-build-the-time-panel-step-size-segmented-control.md`.

## Decisions

- **D1. Steps are fixed durations (owner).** Hour = 1 h, Day = 24 h, Week = 168 h, 30 days = 720 h, added to the UTC instant. Across a daylight-saving change the shown clock time moves by one hour. Same rule as the Square of Nine's date-and-time mode (NFR-A3 decision, 2026-11-12).
- **D2. State, not a provider.** `step` is a field of `WheelState` (ARCH-3: no new provider). Every setter carries it through, via one `copyWith`, so no setter can reset it to Day.
- **D3. This task owns the step arithmetic (owner).** `WheelController.stepBy(int units)` is the one place the moment moves by a step. Criterion 2 stays **unticked** and the task **In Progress** until ZOD-WHL-016's buttons close it. ZOD-WHL-016 and 017 may start once this task's implementation, host tests and code review pass.
- **D4. No range rule here.** `stepBy` applies no 1900 to 2100 limit, as `setMoment` applies none. What a button or playback does at the edge is not decided; it is handed to ZOD-WHL-016 and 017. Until then nothing calls `stepBy` from the UI.
- **D5. A tight option on the segmented control (owner).** `ZodiannSegmentedControl.tightSegments` (default `false`) makes each thumb's side padding 4 px (kit `.seg.steps > span { padding-inline: 4px }`) instead of 12. `WheelStepControl` sets it on the phone layout only, as the kit does. Measured 2026-12-07 with the bundled fonts: at a 254 px control (320 px screen) "30 days" has 36.0 of the 46.4 px it needs; with 4 px padding it has about 52.
- **D6. Criterion 1 on host evidence (owner).** Ticked when widget tests match positions measured from the designer's desktop screenshots (English and Hebrew), noted "not checked on a device". ZOD-WHL-025 gets the device check. One difference from the Hebrew screenshot is accepted (owner) and named in that note: `יום` is 39.5 px wide and keeps its natural width in a 44 px slot (UI-006, MASTER §14), so `שבוע` and `30 יום` sit about 4.5 to 5 px further left than drawn.
- **D7. Layout and semantics.** No `expand` argument: above phone width the track fills the row with content-wide segments at the start edge, on a phone the segments are equal, both as the control already does. The visible label is the field label's style (`ZodiannTextStyles.label` in `text-2`) and is excluded from semantics; the control's group carries the same word as `semanticLabel`, so it is announced once. The label-to-track gap is a new token `ZodiannSize.stepLabelGap = 4`: the kit's 6 px field gap less the 2 px the control's 44 px slot adds above its 40 px track.
- **D8. Start condition (owner).** This task proceeds on ZOD-WHL-014's implementation, host tests and review; ZOD-WHL-014's device check stays open and nothing here depends on it.

## Global Constraints

- Shell commands: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then `"$D/flutter"` / `"$D/dart"`. Not `fvm.bat`. One package's tests at a time (low memory); after an interrupted run, run only what is left.
- Every command states its directory from the repository root.
- Colours only from theme extensions; layout numbers only from `packages/shared_ui/lib/src/theme/tokens/`; text styles derive from `ZodiannTextStyles` roles.
- Copy only through the ARB files, verbatim from `kit.js`, English and Hebrew; commit the regenerated `zodiann_localizations*.dart`. Keep the ARB files' existing line endings.
- `test/architecture` runs with `"$D/dart" test test/architecture` from the repository root, never `flutter test`.

## Review Focus

1. A chosen step survives a drag, a typed date, **Now** and a drag-mode change (Task 1).
2. At 320 px all four labels are whole, English and Hebrew; at tablet width beside the field (about 286 px) too (Task 3).
3. A Day step across a clock change is exactly 24 h, and the field shows the shifted clock time (Task 1).
4. At large text scale on 320 px the labels may ellipsize, but nothing overflows and each segment still announces its full label (Task 3).
5. Choosing a step changes neither the moment nor the pointer and asks the ephemeris for nothing (Task 3).

---

### Task 1: The step in the wheel state

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`
- Test: `packages/feature_wheel/test/state/wheel_state_test.dart`

**Interfaces:**
- Produces: `enum WheelStep { hour, day, week, thirtyDays }` with `final Duration length`; `WheelState.step` (constructor default `WheelStep.day`, so existing call sites compile); `WheelState copyWith({double? pointerLongitude, WheelDragMode? dragMode, DateTime? moment, WheelStep? step})`; `WheelController.setStep(WheelStep step)`; `WheelController.stepBy(int units)`.

- [ ] **Step 1: Write failing tests** (override `wheelClockProvider` with `testMoment`, 2026-11-09 10:00Z):
  - the initial `step` is `WheelStep.day`; `WheelStep.values.map((s) => s.length)` is `[Duration(hours: 1), Duration(hours: 24), Duration(hours: 168), Duration(hours: 720)]`;
  - `setStep(WheelStep.week)` changes `step` only (pointer, mode, moment unchanged) and notifies once; the same step again does not notify;
  - after `setStep(WheelStep.week)`, each of `setPointerLongitude(42)`, `setDragMode(WheelDragMode.changeDate)`, then `setMoment(DateTime.utc(2027))` followed by `setNow()` on the same container (so `setNow` really changes the moment), leaves `step` at `week`;
  - `stepBy(1)` and `stepBy(-1)` for each step give `testMoment.add(step.length)` and `testMoment.subtract(step.length)`; changing the step changes the delta of the next `stepBy`;
  - `stepBy(3)` gives `testMoment.add(step.length * 3)` and `stepBy(-3)` the matching subtraction; `stepBy(0)` changes nothing and does not notify;
  - `stepBy` leaves pointer, mode and step alone;
  - from `DateTime.utc(2026, 3, 26, 10)` with the Day step, `stepBy(1)` gives `DateTime.utc(2026, 3, 27, 10)`, and `formatWheelMoment(..., hebrew: false)` in `RuleZone.israel2026()` goes from `26/03/2026 12:00` to `27/03/2026 13:00` (`test/support/fake_zone.dart`);
  - states differing only in `step` are unequal; equal states have equal hash codes.
- [ ] **Step 2: Run** `"$D/flutter" test test/state/wheel_state_test.dart` in `packages/feature_wheel`. Expected: FAIL (`WheelStep` undefined).
- [ ] **Step 3: Implement.** The three existing setters move to `copyWith`; keep their `if (next != state)` guard and their argument checks. Update the class doc ("the pointer, the drag mode, the moment and the step").
- [ ] **Step 4: Run** the same file, then the package suite (`"$D/flutter" test`). Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-015): add the step size to the wheel state`.

### Task 2: A tight option on `ZodiannSegmentedControl`

**Files:**
- Modify: `packages/shared_ui/lib/src/widgets/zodiann_segmented_control.dart`, `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart`, `docs/development/shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md` (note: "ZOD-WHL-015 added `tightSegments` (default false): 4 px thumb side padding instead of 12 (kit `.seg.steps` phone rule).")
- Test: `packages/shared_ui/test/widgets/segmented_control_test.dart`, `packages/shared_ui/test/theme/dimensions_test.dart`

**Interfaces:**
- Produces: `ZodiannSegmentedControl({..., bool tightSegments = false})`; `ZodiannSize.segmentTightPadding = 4.0`.

- [ ] **Step 1: Write failing tests:** with `tightSegments: true` and content-wide segments, `thumb width - label width` is `8` for a segment wider than the 44 px minimum slot (default: `24`, as today); with `tightSegments: true, expand: true` in a 254 px parent, the label of the widest of `Hour / Day / Week / 30 days` (value `Day`, bundled fonts loaded with `load_bundled_fonts.dart`) is not cut (`getMaxIntrinsicWidth` of its `RenderParagraph` fits its width), and with `tightSegments: false` it is cut; the track stays 40 px in a 44 px layout; in `dimensions_test.dart`, the `.seg.steps > span` `padding-inline` parsed from `wheel.html` equals `ZodiannSize.segmentTightPadding` (with a local unanchored `rule` helper, as the ZOD-WHL-008 checks in that file use, then `_px(body, 'padding-inline')`).
- [ ] **Step 2: Run** `"$D/flutter" test test/widgets/segmented_control_test.dart test/theme/dimensions_test.dart` in `packages/shared_ui`. Expected: FAIL (no named parameter `tightSegments`; no `segmentTightPadding`).
- [ ] **Step 3: Implement.** One local inset (`tightSegments ? ZodiannSize.segmentTightPadding : ZodiannSpace.s3`) feeds both the thumb padding (less the 1 px ring) and `natural()`.
- [ ] **Step 4: Run** the same two files, then the whole `shared_ui` suite (the UI-006 sheet test must pass unchanged). Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-015): add a tight padding option to the segmented control`.

### Task 3: `WheelStepControl`

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_step_control.dart`
- Create: `packages/feature_wheel/test/time/wheel_step_control_test.dart`, `test/time/wheel_step_control_fidelity_test.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export), `packages/feature_wheel/test/support/load_wheel_fonts.dart` (a loader for the two Medium faces), `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (`stepLabelGap`), `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated), `packages/shared_ui/test/l10n/screen_copy_test.dart`, `packages/shared_ui/test/theme/dimensions_test.dart`

**Interfaces:**
- Consumes: Task 1 (`WheelStep`, `wheelStateProvider`, `setStep`), Task 2 (`tightSegments`).
- Produces: `class WheelStepControl extends ConsumerWidget` with a `const WheelStepControl({super.key})`. It declares no provider.

New ARB keys (with `@` descriptions), mapped in `screen_copy_test.dart` to the kit keys in brackets: `wheelTimeStep` "Step" / "צעד" (`step`), `wheelTimeStepHour` "Hour" / "שעה" (`hour`), `wheelTimeStepDay` "Day" / "יום" (`day`), `wheelTimeStepWeek` "Week" / "שבוע" (`week`), `wheelTimeStepThirtyDays` "30 days" / "30 יום" (`d30`).

- [ ] **Step 1: Write failing tests.** In `screen_copy_test.dart` add the five kit-key mappings; in `dimensions_test.dart` assert `ZodiannSize.stepLabelGap == ZodiannSize.fieldGap - 2`. Both new `feature_wheel` test files load fonts with the new Medium loader in `load_wheel_fonts.dart` (with its existing loaders as needed), not shared_ui's `load_bundled_fonts.dart`. Behaviour (`wheel_step_control_test.dart`, a `ProviderScope` harness in the style of `test/support/time_harness.dart`):
  - the label "Step" and the four options in the order Hour, Day, Week, 30 days; `Day` is selected at start;
  - tapping `Week` sets `WheelStep.week` and moves the selection; moment and pointer unchanged;
  - setting the step on the controller moves the selection;
  - with `WheelScreen` and the control under one scope and a `FakePort`, tapping `Hour` leaves `port.calls` unchanged;
  - semantics: one node labelled `Step` (the group), four buttons with their labels, only the chosen one selected; Tab reaches a segment and Space selects it;
  - Hebrew: Hebrew copy; `שעה` is the rightmost segment;
  - at screen width 320 with the control 254 wide, and at screen width 700 with the control 286 wide, English and Hebrew, no label is cut (bundled fonts, `setUpAll`); at 320 with text scale 2.0 there is no exception and each segment keeps its full semantic label.
- [ ] **Step 2: Write failing fidelity tests** (`wheel_step_control_fidelity_test.dart`, bundled fonts including Medium; screen 1440, control 428 wide, positions relative to the control's left edge, tolerance 3 px, literals measured from the two PNGs):
  - the drawn track is 428 wide and 40 high;
  - English: the `Day` thumb spans x 59 to 106 and is 32 high; the `Hour` text starts at x 16; the `30 days` text ends at x 226;
  - Hebrew: the `יום` thumb spans x 332 to 372; the `שעה` text ends at x 412; the `שבוע` text box is at x 285 to 314 and `30 יום` at x 225 to 259. The last two are the app's positions, not the screenshot's (which draws them from about 290 and 230): the accepted difference of D6 (the same 44 px slot also draws the `יום` thumb about 2 to 2.5 px left of the screenshot, inside the tolerance);
  - the label's bottom is 6 px above the track's top, and its start edge is the track's start edge;
  - the label is `text-2` in both themes.
  Before writing the literals, open both PNGs and confirm the screenshot-derived ones (all but the `שבוע` and `30 יום` boxes, D6); if one of those differs by more than the tolerance from what the control draws, stop and report it rather than widening the tolerance.
- [ ] **Step 3: Run** `"$D/flutter" test test/time/wheel_step_control_test.dart test/time/wheel_step_control_fidelity_test.dart` in `packages/feature_wheel`. Then `"$D/flutter" test test/l10n/screen_copy_test.dart test/theme/dimensions_test.dart` in `packages/shared_ui`. Expected: FAIL (`WheelStepControl`, getter `wheelTimeStep` and `stepLabelGap` undefined).
- [ ] **Step 4: Implement.** Add the ARB keys and run `"$D/flutter" gen-l10n` in `packages/shared_ui`. The widget is a stretch `Column` (label, `stepLabelGap`, control), watching `wheelStateProvider.select((s) => s.step)`; `tightSegments: ZodiannLayout.of(context) == ZodiannLayout.phone`.
- [ ] **Step 5: Run** the two files, the `feature_wheel` suite, `"$D/flutter" test test/l10n test/theme/dimensions_test.dart` in `packages/shared_ui`, and `"$D/dart" test test/architecture` from the repository root. Expected: PASS.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-015): add the step-size control`.

### Task 4: Review, verification and records

- [ ] **Step 1:** The independent whole-branch review (superpowers:requesting-code-review); fix important findings test-first.
- [ ] **Step 2:** Verify on the final head, one at a time: `"$D/dart" run melos run lint` from the repository root; the `shared_ui` and `feature_wheel` suites; `"$D/dart" test test/architecture`. Record counts and the commit.
- [ ] **Step 3: Records.** Task file: criterion 1 ticked with "host only, not checked on a device" and the accepted Hebrew difference (D6); criterion 2 open, naming ZOD-WHL-016; status In Progress. `docs/development/TASKS.md` status. `docs/PROGRESS.md`: Current Task, Technical Decisions (D1, D3 with the 016/017 start condition under Blockers, D5, D6's Hebrew difference), the D8 start condition under Blockers, Verification, Git State, Next Recommended Task. Task notes: ZOD-WHL-016 (call `stepBy(±1)`; close this task's criterion 2; decide the behaviour at the 1900/2100 edge, D4), ZOD-WHL-017 (call `stepBy(1)`; the same edge question), ZOD-WHL-025 (place `WheelStepControl` between the field row and the transport row; its 44 px slot already adds 2 px above and below the 40 px track; at tablet width it sits beside the field; run the device check).
- [ ] **Step 4:** Commit `docs(ZOD-WHL-015): record the implementation and hand-offs`, push and open the PR per the workflow.

## Risks and open items

- **Range edge (D4):** open, for ZOD-WHL-016 and 017.
- **Screenshot measurements** are read from a rendered design image; the 3 px tolerance covers text rasterisation. One known layout difference: Hebrew `שבוע` and `30 יום` (the 44 px slot of `יום`, D6).
- **Large text on 320 px:** labels ellipsize (the control's existing `nowrap` behaviour, as the kit).
- **Painter repaint:** `step` is part of `WheelState` equality, so choosing a step repaints the wheel once. Harmless; not changed.
- **Subagents:** none; the tasks run in sequence over shared interfaces.

## Plan review

### Round 1 (independent, `plan-reviewer`, on `108fc48`)

Verdict: needs user decision (two, both answered). The reviewer measured a prototype of the control with the bundled fonts in a scratch copy.

| ID | Severity | Finding | Done |
|----|----------|---------|------|
| I1 | Important | Hebrew `שבוע` and `30 יום` miss the screenshot by about 5 px, and the test did not look | Positions pinned in the fidelity test; difference named in D6, Risks and the records. Applied |
| I2 | Important | `stepBy` tested only with ±1; 0 unspecified | ±3 and 0 cases in Task 1. Applied |
| M1 | Minor | "30 days" needs 46.4 px, not 45.9 | D5. Applied |
| M2 | Minor | The decisions header line | Removed. Applied |
| M3 | Minor | No RED run for the copy test; vague l10n command | Task 3. Applied |
| M4 | Minor | New tokens not pinned in `dimensions_test.dart` | Tasks 2 and 3. Applied |
| M5 | Minor | The `setNow` case could be a no-op | Task 1. Applied |
| M6 | Minor | Font loader not named | Task 3. Applied |
| M7 | Minor | The UI-006 note had no content | Task 2. Applied |
| M8 | Minor | `formatWheelMoment` needs `hebrew:` | Task 1. Applied |
| N1 | Decision | The Hebrew difference against criterion 1 | Owner: accept and record (D6) |
| N2 | Decision | ZOD-WHL-014 is still In Progress | Owner: proceed (D8) |

### Round 2 (focused, `plan-reviewer`, on `108fc48..99a3719`)

Verdict: approve. All round 1 findings resolved; no Critical or Important finding. The Hebrew and English positions were re-derived from the font advance widths; no tests were run.

| ID | Severity | Finding | Done |
|----|----------|---------|------|
| M1 | Minor | The "stop and report" rule contradicted the two pinned app positions | Task 3 Step 2. Applied |
| M2 | Minor | The `יום` thumb is also offset by its slot, inside the tolerance | Task 3 Step 2. Applied |
| M3 | Minor | Task 2's run commands and the parsing helper | Task 2. Applied |

Open items: none. The 1900 to 2100 edge behaviour of a step is left to ZOD-WHL-016 and 017 (D4).
