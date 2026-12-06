# ZOD-WHL-010 Wheel rotation by drag (rotate-wheel mode): Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dragging on the wheel turns it around its centre, following the touch point's angle, with time unchanged; a segmented control in the panel head picks "Rotate wheel" or "Change date", and a hint beside it describes the active mode.

**Architecture:** The drag mode joins `WheelState` (the screen's one provider, ARCH-3). A pure function turns a touch point into an angle and a grab-anchored drag into a new pointer longitude. A `WheelDragSurface` widget wraps the one canvas, hit-tests against the same `WheelGeometry` the painter uses, and calls `setPointerLongitude` on every pan update. `WheelDragModeBar` is the segmented control plus the hint.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`normalizeDegrees`), `shared_ui` (`ZodiannSegmentedControl`, `ZodiannIcons.rotate` / `datewheel`, text roles, `ZodiannLocalizations`).

**Spec:** `assets/zodiann-specification.md` WH-8, WH-9, T-UI-2; `design-reference/zodiann/MASTER.md` §7.3 "Drag mode"; `_source/wheel.html` lines 108-109 (the segmented control and hint) and `_source/kit.js` `rotate`, `changeDate`, `rotateHint`; task file `docs/development/zodiac-wheel/ZOD-WHL-010-implement-wheel-rotation-via-drag-rotate-wheel-mode.md`.

## Decisions

- **D1. Mode in the one provider.** `WheelState` gains `dragMode` (`enum WheelDragMode { rotateWheel, changeDate }`, default `rotateWheel`) and `WheelController.setDragMode`. No second provider. `WheelState` equality and `hashCode` include it.
- **D2. Grab-anchored rotation.** At pan start, record the touch angle `a0` and the pointer longitude `P0`. On every update with touch angle `a`, set `P = normalizeDegrees(P0 + a0 − a)`. The longitude that was under the finger stays under it. Derivation: a longitude `L` sits at screen angle `90 + L − P` (`WheelGeometry.angleOf`, counter-clockwise from +x); a finger on it satisfies `a = 90 + L − P`, so `P = P0 + a0 − a`. A counter-clockwise finger move therefore lowers the pointer longitude, and the sign ring turns with the finger. No per-event delta accumulation, so no wrap bookkeeping and no drift.
- **D3. Touch angle** is `atan2(−dy, dx)` in degrees for the offset `(dx, dy)` from the wheel centre, screen y down. The wheel's centre and radius come from `WheelGeometry.fit` on the surface's own size, with the same proportion table the canvas uses.
- **D4. Where a drag may start.** Within the outer sign ring's radius (`proportions.signBandOuter · R`) plus a slop of `ZodiannSize.wheelDragSlop` (a new token on `ZodiannSize` in `zodiann_dimensions.dart`, 12 logical px; `feature_wheel` reads it from `shared_ui`, whose barrel already exports `zodiann_dimensions.dart`). A touch outside that does not start a drag, so on a phone the page still scrolls from beside the wheel. A drag that has started continues wherever the finger goes. **Risk, to confirm on a device:** a pan from inside the disc claims vertical drags, so the page cannot be scrolled by starting on the wheel; this is the intended price of WH-8 and is mitigated by the margin around the disc.
- **D5. Dead zone.** Within `ZodiannSize.wheelDragDeadZone` (a token, 8 px) of the centre the angle is unstable (`atan2(0, 0)`). Updates there change nothing, and no NaN or out-of-range value is ever produced. A pan that starts inside the dead zone sets no anchor; the anchor is set lazily at the first update outside it, from the then-current pointer longitude. A finger that crosses the centre and leaves on the far side turns the wheel by about 180° at that moment: that follows from tracking the touch angle (D2) and is intended; the dead zone only guarantees that nothing happens, and nothing spikes, while the finger is inside it.
- **D5a. Pan slop.** The detector uses `dragStartBehavior: DragStartBehavior.down`, so `onPanStart.localPosition` is the touch-down point (not the point 18 px later where Flutter's pan slop is crossed). The start-radius check (D4) and `a0` use that point, and the first update applies the slop's travel at once, which is the grab-anchored result: the longitude under the finger stays under it.
- **D5b. The surface's box.** `WheelDragSurface` is the `GestureDetector` whose child is the `WheelCanvas` itself, so the detector sizes to the canvas box. The geometry is built at event time from the detector's `RenderBox` size (`context.size`), never from a separately computed constraint. A zero-size box gives a zero-radius geometry, and the drag is ignored.
- **D6. Continuous, not on release.** `setPointerLongitude` runs on every `onPanUpdate`; no animation, no smoothing, no debounce. The notifier already skips an unchanged state.
- **D7. Mode gating.** The surface acts only when `dragMode == rotateWheel`. In `changeDate` it ignores the pan; ZOD-WHL-011 fills that branch in. Switching mode during a drag is not possible (the control is not under the finger); a mode change cancels an active gesture's anchor.
- **D8. Time is unchanged.** `WheelState` has no time yet (ZOD-WHL-014). The "time does not change" half of T-UI-2 is checked here by a test that the state's only change from a drag is `pointerLongitude`: every other field of `WheelState` equals its value before the drag (today `dragMode`; ZOD-WHL-014 adds the time field and must extend that test).
- **D9. Placement of the control.** `WheelDragModeBar` is the panel head's content (a `ZodiannSegmentedControl` and the hint in the head's `end` slot as the kit does). It is a widget this task builds and tests alone; ZOD-WHL-025 places it in `ZodiannPanelHead`. `WheelScreen` stays the canvas host plus the drag surface (as D3 of ZOD-WHL-009 left it).
- **D10. Copy** is the kit's, verbatim, EN and HE: `rotate` "Rotate wheel" / "סיבוב הגלגל"; `changeDate` "Change date" / "שינוי תאריך"; `rotateHint` "Drag to turn the wheel. Time stays fixed." / "גוררים כדי לסובב את הגלגל. הזמן לא משתנה."; the change-date hint (kit `wheel.html`, inline there) "Drag counterclockwise to move time forward, one degree per day." / "גרירה נגד כיוון השעון מקדמת את הזמן, מעלה ליום." The change-date hint is the copy the mode switch needs for acceptance criterion 3; ZOD-WHL-011's own "design gap" concerns visual treatment beyond the hint, and that stays open. Segment icons: `ZodiannIcons.rotate`, `ZodiannIcons.datewheel` (kit).
- **D11. Not in this task:** keyboard arrows (ZOD-WHL-012), screen-reader actions (ZOD-WHL-013), the change-date behaviour (ZOD-WHL-011), tap-row snapping (ZOD-WHL-019), frame-rate measurement (ZOD-NFR-002), panel layout (ZOD-WHL-025). No haptics, no inertia: neither is in the spec.
- **D12. Closing ZOD-WHL-009 criterion 2.** A widget test with the drag surface and `UnderPointerReadout` under one `ProviderScope` shows the readout text changing during a drag. If ZOD-WHL-017's playback test already exists, tick criterion 2 and set ZOD-WHL-009 Done; otherwise record the drag half and leave the criterion to ZOD-WHL-017.

## Global Constraints

- Every command states its directory from the repository root; a `cd` does not carry between steps.
- All shell commands: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then call `"$D/flutter"` / `"$D/dart"`. Do not use `fvm.bat`. Run one package's tests at a time (low memory).
- Colours only from theme extensions; layout numbers only from `shared_ui/lib/src/theme/tokens/` (ARCH-7, guarded); text styles derive from `ZodiannTextStyles` roles.
- The drawing never mirrors (L-6): the drag maths is in screen coordinates and ignores the ambient text direction. The mode bar follows the ambient direction.
- One provider per screen (ARCH-3); one canvas (ARCH-5): the surface adds a gesture detector, not per-element widgets.
- On a pointer change `WheelScreen` (which watches the state), the surface under it and the readout rebuild; nothing else does (no other widget watches `pointerLongitude`).

## Review Focus

1. The sign of the rotation (counter-clockwise finger lowers the pointer longitude) and the 0°/360° seam: a drag that crosses 0° must not jump (Task 1).
2. The surface's box equals the painter's box, on desktop and compact tables, with unbounded and padded parents (Task 3).
3. A drag that starts outside the disc is ignored; one that starts inside continues outside it (Task 3).
4. Dead zone: nothing changes or spikes while the finger is inside it, a pan that starts in it anchors lazily, and the ~180° turn on exiting the far side is the stated, intended value (Task 1, Task 3).
5. Hebrew: the mode bar mirrors, the wheel does not, and a drag turns it the same way in both locales (Task 3, Task 4).

---

### Task 1: Drag maths (pure)

**Files:**
- Create: `packages/feature_wheel/lib/src/geometry/wheel_drag.dart`
- Test: `packages/feature_wheel/test/geometry/wheel_drag_test.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export), `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (`ZodiannSize.wheelDragSlop`, `ZodiannSize.wheelDragDeadZone`, each with a doc comment saying it is a wheel drag token, not a kit value, kept in the token file for ARCH-7, in the style of the neighbouring wheel tokens), `packages/shared_ui/test/theme/dimensions_test.dart`

**Interfaces:**
- Produces: `double touchAngle(Offset point, Offset center)` (degrees, counter-clockwise from +x); `final class WheelDragAnchor { WheelDragAnchor({required double touchAngle, required double pointerLongitude}); double longitudeFor(double touchAngle); }` returning `normalizeDegrees(pointerLongitude + anchor.touchAngle − touchAngle)`; `bool wheelDragStartsAt(Offset point, WheelGeometry g)`; `bool inDeadZone(Offset point, WheelGeometry g)`.

- [ ] **Step 1: Write failing tests:** finger at 3, 12, 9, 6 o'clock gives 0°, 90°, 180°, 270°; the anchor returns the start longitude for the start angle; a 30° counter-clockwise finger move from `P0 = 100` gives 70; a clockwise one gives 130; `P0 = 10` and a 30° counter-clockwise move gives 340 (the seam); a full turn returns the start longitude within 1e-9; the result is always in `[0, 360)`; `wheelDragStartsAt` is true at `signBandOuter·R + slop` and false beyond it, false for a zero-radius geometry; `inDeadZone` at 7 px and not at 9 px; `touchAngle` at the centre itself is never used (callers test `inDeadZone` first).
- [ ] **Step 2: Run** `"$D/flutter" test test/geometry/wheel_drag_test.dart` in `packages/feature_wheel`. Expected: FAIL (undefined names).
- [ ] **Step 3: Implement** the functions and the two tokens (with a dimensions test for each value).
- [ ] **Step 4: Run** the same test, and `"$D/flutter" test test/theme/dimensions_test.dart` in `packages/shared_ui`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-010): add the drag maths`.

### Task 2: Drag mode in the wheel state

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`, `lib/feature_wheel.dart` (nothing new to export if the enum lives in `wheel_state.dart`)
- Test: `packages/feature_wheel/test/state/wheel_state_test.dart`

**Interfaces:**
- Produces: `enum WheelDragMode { rotateWheel, changeDate }`; `WheelState({pointerLongitude = 0, dragMode = WheelDragMode.rotateWheel})` with `copyWith`-free equality over both; `WheelController.setDragMode(WheelDragMode)`.

- [ ] **Step 1: Write failing tests:** the default mode is `rotateWheel`; `setDragMode` changes it and leaves the pointer longitude alone; `setPointerLongitude` leaves the mode alone; setting the same mode does not notify (a listener count stays 1); states with equal fields are equal and have equal hash codes.
- [ ] **Step 2: Run** `"$D/flutter" test test/state` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** Keep the class doc's note on WHL-014 adding time.
- [ ] **Step 4: Run** the same command plus the whole `packages/feature_wheel` suite (existing tests construct `WheelState`). Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-010): add the drag mode to the wheel state`.

### Task 3: The drag surface

**Files:**
- Create: `packages/feature_wheel/lib/src/wheel_drag_surface.dart`
- Modify: `packages/feature_wheel/lib/src/wheel_screen.dart` (wrap the canvas), `lib/feature_wheel.dart` (export)
- Test: `packages/feature_wheel/test/wheel_drag_surface_test.dart`, `test/wheel_screen_test.dart`; support `test/support/drag_harness.dart` (the surface, a canvas and `UnderPointerReadout` under one `ProviderScope`, sized like `pumpReadout`)

**Interfaces:**
- Consumes: Task 1 functions, Task 2 state.
- Produces: `class WheelDragSurface extends ConsumerStatefulWidget { const WheelDragSurface({super.key, required this.proportions, required this.child}); }`. It holds the `WheelDragAnchor?` in its `State`, builds `WheelGeometry.fit(size, proportions)` from the box the detector reports, and calls `wheelStateProvider.notifier.setPointerLongitude`.

- [ ] **Step 1: Write failing tests** (each uses `tester.startGesture` / `moveTo` / `up`):
  0. Harness: a wheel radius of at least 150 px, and every move step well over the 18 px pan slop (a 10° step on that wheel is about 26 px); `DragStartBehavior.down` (D5a) is what makes the first move count in full.
  1. A counter-clockwise quarter turn about the centre in `rotateWheel` mode lowers the pointer longitude by 90 (mod 360), in several steps; the readout text changes during the drag, before release (closes ZOD-WHL-009 criterion 2's drag half).
  2. A clockwise move raises it.
  3. The state changes once per `onPanUpdate` (the first move exceeds the slop; the observer count equals the number of moves), not only on release.
  4. A drag crossing 0° does not jump (longitudes 5 → 355 in one 10° step).
  5. Only `pointerLongitude` changes; every other `WheelState` field equals its pre-drag value (D8).
  6. In `changeDate` mode the same drag changes nothing.
  7. A touch outside the start radius changes nothing, while a drag that starts inside and ends outside keeps turning.
  8. Dead zone: updates inside it leave the state unchanged; after the finger exits on the opposite side the longitude equals `normalizeDegrees(P0 + a0 − a_exit)` (a stated expected value, about 180° away); no value is NaN or outside `[0, 360)`.
  8a. A touch-down at the exact centre, then a move outward: no jump, and the anchor is the first point outside the dead zone.
  8b. A touch-down just inside the start radius (the touch-down point, not the post-slop point) starts a drag when followed by a move of at least 20 px (so the pan slop is crossed); one just outside does not, even if the move ends inside the radius.
  9. Desktop and compact proportion tables, a padded parent and a parent with one unbounded axis: the angle the surface computes for a touch on a known longitude's marker equals that longitude's angle in `WheelGeometry` (same box as the painter).
  10. Hebrew locale: the same drag gives the same longitude (the drawing does not mirror).
  11. The painter's repaint count per move is one (a recording `WheelLayer` counts paints), and a counting widget placed beside the screen (not in it) that does not watch the state does not rebuild.
- [ ] **Step 2: Run** `"$D/flutter" test test/wheel_drag_surface_test.dart` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** `GestureDetector(dragStartBehavior: DragStartBehavior.down, onPanStart, onPanUpdate, onPanEnd, onPanCancel, behavior: HitTestBehavior.translucent)` around the `WheelCanvas` (D5b); pan start allows the drag only when `wheelDragStartsAt` and mode is `rotateWheel`, and sets the anchor only if the point is not in the dead zone (D5); `onPanUpdate` skips the dead zone, sets a missing anchor lazily, then `longitudeFor`; end and cancel clear the anchor. Use `ref.listen` on the mode to clear the anchor on a change. Add the surface to `WheelScreen`.
- [ ] **Step 4: Run** the same test, `test/wheel_screen_test.dart` and the whole package suite. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-010): rotate the wheel by dragging`.

### Task 4: The mode bar and its copy

**Files:**
- Create: `packages/feature_wheel/lib/src/wheel_drag_mode_bar.dart`
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (and generated files), `packages/shared_ui/test/l10n/screen_copy_test.dart`, `packages/feature_wheel/lib/feature_wheel.dart`
- Test: `packages/feature_wheel/test/wheel_drag_mode_bar_test.dart`

**Interfaces:**
- Produces: `class WheelDragModeBar extends ConsumerWidget`: a `ZodiannSegmentedControl<WheelDragMode>` (labels `wheelDragRotate`, `wheelDragChangeDate`; icons `rotate`, `datewheel`; `semanticLabel` from a new key) beside a hint (`wheelDragRotateHint` / `wheelDragChangeDateHint`, 12 px regular, `text-2`; read through the `ZodiannTextStyles` theme extension like the other widgets, as `label.copyWith(fontWeight: FontWeight.w400)`; an inline `copyWith` because one 12-regular use does not justify a new role; as `label` is 12 medium and no role is 12 regular) that follows `state.dragMode`.

- [ ] **Step 1: Write failing tests:** the control shows "Rotate wheel" selected by default with the rotate hint; tapping "Change date" sets `dragMode` and shows the change-date hint; tapping back restores both; the strings match the kit's in EN and HE; the bar fits a 320 px phone width at text scale 2.0 without overflow (the hint wraps or drops to its own line, nothing clipped); Hebrew mirrors the bar; the segments and hint are in semantics (asserted with `find.bySemanticsLabel` on the control's semantic label and each segment label, EN and HE).
- [ ] **Step 2: Run** `"$D/flutter" test test/wheel_drag_mode_bar_test.dart` in `packages/feature_wheel` and `"$D/flutter" test test/l10n/screen_copy_test.dart` in `packages/shared_ui`. Expected: FAIL.
- [ ] **Step 3: Implement.** ARB entries with descriptions naming the kit key and ZOD-WHL-010; run `"$D/flutter" gen-l10n` in `packages/shared_ui`.
- [ ] **Step 4: Run** both commands again. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-010): add the drag-mode bar`.

### Task 5: Fidelity check of the bar against the design

**Files:**
- Test: `packages/feature_wheel/test/wheel_drag_mode_bar_fidelity_test.dart`; fixtures only if the existing wheel fidelity tests use them for non-canvas widgets (follow `pointer_fidelity_test.dart`'s approach; a golden is not required where a geometry assertion shows the same).

- [ ] **Step 1:** Compare the bar's geometry with `design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` and `_source/wheel.html` (control height 40 in a 44 box, hint 12 regular/`text-2` (the Task 4 role), hint at the end edge). Assert what the kit specifies; record any difference in the plan's notes instead of silently adjusting.
- [ ] **Step 2: Run** the test. Expected: PASS.
- [ ] **Step 3: Commit** `test(ZOD-WHL-010): check the drag-mode bar against the design`.

### Task 6: Verification and records

- [ ] **Step 1:** `"$D/dart" format --set-exit-if-changed` and `"$D/flutter" analyze` in `packages/feature_wheel` and `packages/shared_ui`. Expected: no changes, no issues.
- [ ] **Step 2:** The whole suites of `packages/feature_wheel` and `packages/shared_ui`, one at a time, then `"$D/dart" test test/architecture` at the repository root. Expected: all pass.
- [ ] **Step 3:** Independent whole-branch code review (fresh reviewer); fix important findings test-first.
- [ ] **Step 4:** Update the task file (status, criteria ticked only where verified, the notes for ZOD-WHL-011, 012, 013, 025; the ZOD-WHL-011 note names the ARB keys `wheelDragChangeDateHint` and `wheelDragChangeDate`, so that task consumes them and does not add the hint again), `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, commands with results and the head commit). Tick ZOD-WHL-009 criterion 2 only per D12.
- [ ] **Step 5:** Push, open the PR, record its link and the CI result.

## Acceptance mapping

| Criterion | Where it is met |
| --- | --- |
| T-UI-2, rotate-mode part: the drag rotates the display, time does not change | Task 3 tests 1, 2, 5 (the time half is the state check of D8 until ZOD-WHL-014 adds time) |
| Rotation tracks the touch angle continuously and smoothly | D2, D6; Task 3 tests 3, 4, 8, 11 |
| Hint text follows the mode, per the screenshot | D10; Task 4, Task 5. Checked in isolation: the bar is not reachable in the running app until ZOD-WHL-025 places it. |
| Not on a device | The `/wheel` route is a stub (D9), so there is no on-device check; the drag feel and the phone scroll trade-off (D4) are confirmed when ZOD-WHL-025 wires the screen. |

## Plan review

### Round 1 (verdict: approve after corrections)

No Critical findings; no item needed a user decision.

| ID | Severity | Finding | Done |
| --- | --- | --- | --- |
| I1 | Important | Pan slop: `onPanStart` fires about 18 px late; tests 1, 3, 4 and the start-radius check would be wrong | Applied: D5a (`DragStartBehavior.down`), test 0 harness rule, test 3 reworded |
| I2 | Important | A pan that starts in the dead zone has a garbage anchor | Applied: D5 lazy anchor, test 8a |
| I3 | Important | Test 8 ("does not jump") contradicted D2 | Applied: D5 and test 8 reworded to the stated ~180° value |
| I4 | Important | Hint size 13 vs the kit's 12; no 12 regular role | Applied: Task 4 names `label` with `w400`; Task 5 agrees |
| I5 | Important | Token names inconsistent (`k` prefix) | Applied, then corrected in round 2 (C1): `ZodiannSize.wheelDragSlop` / `wheelDragDeadZone` |
| I6 | Important | How the surface gets its box was vague | Applied: D5b, test 9 adds an unbounded-axis parent |
| M1 | Minor | Rebuild constraint wrong (`WheelScreen` watches the state) | Applied: constraint and test 11 reworded |
| M2 | Minor | Criterion 3 is checked only in isolation | Applied: acceptance table says so |
| M3 | Minor | ZOD-WHL-011 must consume, not re-add, the hint | Applied: Task 6 Step 4 |
| M4 | Minor | Semantics assertions unnamed | Applied: Task 4 test |

Open items: none after round 2 (below).

### Round 2 (verdict: approve after corrections)

No Important findings; no item needed a user decision. Round 1's I1 to I4, I6 and M1 to M4 were confirmed resolved.

| ID | Severity | Finding | Done |
| --- | --- | --- | --- |
| C1 | Critical | `ZodiannDimensions` is not a class; the tokens live on `ZodiannSize` (the file name is `zodiann_dimensions.dart`). The round 1 fix for I5 had introduced the wrong name | Applied: `ZodiannSize.wheelDragSlop` / `wheelDragDeadZone` everywhere, with doc comments in the style of the neighbouring wheel tokens; the barrel already exports the file |
| M1 | Minor | The hint style is read through the `ZodiannTextStyles` theme extension; say why `copyWith` and not a new role | Applied: Task 4 |
| M2 | Minor | Test 8b needs a move of at least 20 px for `onPanStart` to fire | Applied: test 8b |

The two-round limit for this cycle is reached. The corrections were a rename checked against the code (`grep` finds no `ZodiannDimensions` or `kWheelDrag` left in this plan) and two local wording changes; no open items remain.

## Corrections made during implementation

Found by the independent whole-branch review and fixed test-first (`c188319`); the decisions above are amended as follows.

- **D4, D5a and test 0 (pan slop):** Flutter's touch pan recognizer accepts after 36 px, not 18, while a vertical scroll parent accepts after 18. A plain `GestureDetector` therefore lost a mostly vertical drag to a scrolling page. The surface uses its own `PanGestureRecognizer` that takes a single finger on the wheel at once (so the slop no longer matters) and refuses a touch outside the start radius, a second finger, and any touch in change-date mode. The risk in D4 is the opposite of what it said: drags that start on the wheel turn it, and drags that start beside the disc scroll the page.
- **D9 and Task 4:** `WheelDragModeBar` is a `ZodiannPanelHead` (control as `leading`, hint as `end`), so the hint sits at the panel head's end edge (kit `.panel-head .end`) and drops below the control on a phone; it is no longer a bare `Wrap`.
- **Task 3 test 11:** split into a recording-layer paint count (one paint per move) and a select-only consumer that must not rebuild; the earlier sibling "bystander" test could not fail and was removed.
- **Task 5:** the control's 44 px slot is asserted; the 40 px drawn track is covered by `shared_ui`'s own tests.
- **Task 4:** the segmented control has no group `semanticLabel`: the owner's rule is copy from the kit only and the kit has no such string.
