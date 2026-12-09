# ZOD-WHL-012: External-keyboard controls for the wheel — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When the wheel holds keyboard focus, Left/Right move it one degree (ten with Shift), following the selected drag mode, and a dashed `focus` ring shows outside the rim (WH-10, MASTER §7.2).

**Architecture:** One mode-aware controller method, `WheelController.turnBy(int degrees)` (positive = counter-clockwise), holds the behavior: rotate mode lowers the pointer longitude through `setPointerLongitude`; change-date mode moves the moment by that many days, clamped to the supported range, and pauses playback. It is the single entry point ZOD-WHL-013 (screen-reader actions) will reuse. `WheelDragSurface` gains a `Focus` that maps the arrow keys to `turnBy`, and a small `WheelFocusRing` painter, shown while the wheel is focused by keyboard, is drawn above the canvas.

**Tech Stack:** Flutter 3.50.0 (FVM pin), Riverpod `Notifier`, `Focus` / `HardwareKeyboard`, `CustomPaint`, `SupportedDateRange` from `astro_core`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-012-implement-external-keyboard-controls-for-the-wheel.md`; specification WH-9, WH-10, NFR-C3; `design-reference/zodiann/MASTER.md` §7.2 (Focus WH-10), §4 focus token (2 px `focus`).

**Branch:** `task/ZOD-WHL-012-external-keyboard-controls` (from `main` @ `209171d`, which contains the merged ZOD-WHL-011).

**Dependencies:** ZOD-WHL-010 and ZOD-WHL-011 are merged.

## Global Constraints

- 1° of key = 1° of pointer longitude in rotate mode; 1° = 1 day = 24 h of absolute time in change-date mode (the same ratio as the drag, WH-9). Shift is ×10. Whole degrees only, so the day arithmetic is exact (`Duration(days: n)`).
- The supported range is 1900-01-01T00:00:00Z to the last microsecond of 2100-12-31 (`SupportedDateRange`).
- The wheel never mirrors in Hebrew (L-6); the arrow keys mean the same direction in both languages (Left = counter-clockwise).
- One screen-state provider (ARCH-3; `test/architecture/wheel_single_provider_test.dart` stays unchanged). Focus is widget-local, not provider state.
- Colours and sizes from tokens (ARCH-7): `ZodiannSurfaces.focus`, `ZodiannStates.focusRingWidth`. No literal colours.
- No new string, no new dependency, no change to the painter layers or the fidelity fixtures.
- Keep each file's line endings.

## Decisions

Product decisions D1 to D3 were made by the product owner on 2026-12-09.

- **D1 (product owner):** **Left = counter-clockwise, Right = clockwise.** This matches the drag. Rotate mode: Left lowers the pointer longitude (`setPointerLongitude(current − n)`), Right raises it. Change-date mode: Left advances time `n` days, Right goes back `n` days (WH-9: counter-clockwise advances). The wheel never mirrors, so this holds in Hebrew.
- **D2 (product owner):** a key press in **change-date mode pauses playback**, as a change-date drag does (ZOD-WHL-011 D5), so the next tick cannot overwrite the press. A rotate-mode press leaves playback alone, like a rotate drag. This answers the ZOD-WHL-017 note for the wheel's keys; the buttons and date field are unchanged. The screen-reader actions (ZOD-WHL-013) reuse `turnBy` and so get the same rule.
- **D3 (product owner):** at the 1900 to 2100 edge a change-date press **clamps** to the limit (`SupportedDateRange.start` / `end`), as the drag does, rather than ignoring the press like `stepBy`. This answers the ZOD-WHL-016 note for the wheel. Playback is paused even when the press lands on the limit already (the press is the intent).
- **D4:** the behavior lives in `WheelController.turnBy(int degrees)`, not in the widget, so it is unit-testable without a widget tree and ZOD-WHL-013 calls the same method. `degrees > 0` is counter-clockwise. `turnBy(0)` does nothing, not even pause. Rotate mode: `setPointerLongitude(pointerLongitude − degrees)` (it normalises and cancels a running snap, per the ZOD-WHL-019 note). Change-date mode: `cancelSnap()`, `pause()`, then `goToMoment(clamp(moment + degrees days))`. `goToMoment` (not `setMoment`) counts a reset so the date field drops typed or rejected text, as the drag's grab does (ZOD-WHL-011 D7).
- **D5:** keys act only while the wheel's own `Focus` node has primary focus. A focused date field, button or crossings field keeps its arrows (text caret, segmented control), because the key event goes to the focused node first and the wheel never sees it. The wheel is a focus stop in the tab order at its place in the screen's widget order; this task does not reorder the screen (ZOD-WHL-025 composes it).
- **D6:** key handling uses `Focus.onKeyEvent`, reacting to `KeyDownEvent` and `KeyRepeatEvent` (holding the key repeats at the platform's rate; each repeat is one more step) for `arrowLeft` / `arrowRight` only. Shift is read from `HardwareKeyboard.instance.isShiftPressed`. If Control, Alt or Meta is held the event is `ignored` so no shortcut is swallowed. Up and Down are ignored (WH-10 names only left and right). A handled event returns `KeyEventResult.handled`, so it does not scroll the page.
- **D7:** the ring shows when the node has focus **and** `FocusManager.instance.highlightMode` is `traditional` (keyboard), the way Flutter's own controls show focus: Tab shows it (the acceptance criterion), a mouse click or a touch does not. A **mouse** pointer-down inside the drag start radius also requests focus (`details.kind == PointerDeviceKind.mouse`, through a private `_takeFocusForMouse(details)` helper that `_start` calls after `cancelSnap()`: in the change-date branch immediately after `leaveTextField()` and before its early `return`, and in rotate mode just before the anchor is taken, so the order is always `leaveTextField()` then `requestFocus()` and a half-typed date is applied before focus moves), so a mouse user can click the wheel and then use the arrows. A **touch** does not request focus: it would move focus off a focused date field, dismiss the soft keyboard mid-drag and commit half-typed text, a regression the criterion does not need (the ring is hidden for touch anyway). Where the platform keeps `traditional` mode after a mouse press (desktop), the ring shows, as for every other control.
- **D8:** the ring is a separate widget, `WheelFocusRing`, a `CustomPaint` in an `IgnorePointer` stacked above the canvas inside `WheelDragSurface`. It is not a `WheelLayer`, because a layer is a pure function of `WheelState` and focus is not in it. It builds `WheelGeometry.fit(size, proportions)` from its own box, exactly like the drag surface, so ring and canvas cannot disagree. The ring is a circle of radius `ringRadius(signBandOuter) + focusRingGap + focusRingWidth/2`, stroke `focusRingWidth` in `ZodiannSurfaces.focus`, dashed. The dash pattern is a design gap: MASTER names only "dashed" (no reference file shows it). Use 6 px dash, 4 px gap, drawn as `drawArc` segments, round to an integer count so the pattern closes evenly. Say so in the PROGRESS note, as other gaps are.
- **D9:** the ring must stay inside the canvas's box on both proportion tables. The compact and desktop tables leave room below the rim (`extentBottom` is larger than `signBandOuter`); a test asserts the ring's outer radius stays inside the fitted box on both.
- **D10:** a key press during a touch drag in progress is not specially handled. The drag's next update sets the wheel from its own anchor, so the finger wins; a hardware keyboard and a finger at once is not a case the task defines.
- **D11:** key-repeat on a play or step button (the "holding Enter or Space repeats the toggle" note from ZOD-WHL-017) belongs to the transport row, not the wheel. It is not changed here; recorded as still deferred.
- **D12:** equivalence between a physical and an external Bluetooth keyboard (acceptance 3) follows from both reaching Flutter as the same `KeyEvent` stream: the handler reads logical keys only, never a device type. Proved with tests that send the same keys under different `platform` values in `flutter_test`, and left to the device check (ZOD-WHL-025) for a real Bluetooth keyboard.

## Review Focus

- `turnBy`'s direction signs in both modes (D1), the clamp (D3) and the pause rule (D2).
- That a focused text field keeps its arrow keys (D5) and that a handled arrow does not leak.
- That the ring cannot be clipped and uses tokens only (D8, D9).
- That key handling ignores modifier combinations (D6).

## Execution

Default: sequential, in this session (`executing-plans`). No subagent split: the three tasks share `wheel_state.dart` and `wheel_drag_surface.dart` and depend on each other.

All commands use the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter`), because the FVM launcher swallows exit codes, and run one package at a time.

### Task 1: `WheelController.turnBy`

**Files:** modify `packages/feature_wheel/lib/src/state/wheel_state.dart`; test `packages/feature_wheel/test/state/wheel_turn_by_test.dart` (new; reuse the existing state-test container setup).

- [ ] **Step 1 (red):** write tests, each failing for the right reason (`turnBy` is undefined):
  - rotate (starts that are multiples of 0.5, so equality is exact; any other start uses `closeTo(..., 1e-9)`): `turnBy(1)` lowers the longitude by exactly 1; `turnBy(-1)` raises it by 1; `turnBy(10)` / `turnBy(-10)` by 10; from 0.5, `turnBy(1)` gives 359.5 (wraps); from 359.5, `turnBy(-1)` gives 0.5.
  - rotate: cancels a running snap (the pointer stops where `turnBy` put it); does not pause playback; leaves the moment and `momentResets` alone.
  - change-date: `turnBy(1)` moves the moment exactly `+1 day`, `turnBy(-1)` `−1 day`, `turnBy(10)` `+10 days`; the pointer longitude is unchanged; `momentResets` increases by 1.
  - change-date: pauses a playing wheel; stays paused.
  - change-date edge: from 1900-01-03, `turnBy(-10)` gives exactly `SupportedDateRange.start`; from 2100-12-30, `turnBy(10)` gives exactly `SupportedDateRange.end`; at the limit already, the moment is unchanged and playback is still paused (D3).
  - `turnBy(0)` changes nothing and does not pause, in both modes.
  - DST: in a zone with a spring-forward day, `+1 day` is 24 h of absolute time (the shown local hour may jump, accepted as for the drag).
- [ ] **Step 2:** `cd packages/feature_wheel && $HOME/fvm/versions/3.50.0/bin/flutter test test/state/wheel_turn_by_test.dart`. Expected RED: a compile error, `The method 'turnBy' isn't defined for the type 'WheelController'`; the whole file fails to load, not individual tests.
- [ ] **Step 3 (green):** add `turnBy` to `WheelController` per D4, with a doc comment naming WH-10, the sign convention and the edge. Compute the clamp as `moment + Duration(days: degrees)`, then `SupportedDateRange.classify` / compare to `start` and `end`.
- [ ] **Step 4:** the same command, expected `All tests passed!`; then `$HOME/fvm/versions/3.50.0/bin/flutter test test/state` in the package; then from the repo root `cd ../.. && $HOME/fvm/versions/3.50.0/bin/dart test test/architecture`. Record exit codes and counts (no number pre-claimed).
- [ ] **Step 5:** commit `feat(ZOD-WHL-012): add the wheel's one-degree turn`.

### Task 2: Keyboard `Focus` on `WheelDragSurface`

**Files:** modify `packages/feature_wheel/lib/src/wheel_drag_surface.dart`; test `packages/feature_wheel/test/wheel_keyboard_surface_test.dart` (new, on `pumpDragWheel`; add a `focusWheel(tester)` helper to the harness only if two tests need it).

- [ ] **Step 1 (red):** widget tests, failing because nothing handles keys:
  - Tab from the start of the screen puts primary focus on the wheel's node (find it by a `Key('wheel-focus')`).
  - rotate mode: Left lowers the longitude by exactly 1, Right raises it by 1; Shift+Left by exactly 10; key repeat (`sendKeyRepeatEvent`) steps again.
  - change-date mode: Left advances the shown moment 1 day, Shift+Right goes back 10; pauses a playing wheel; the pointer longitude does not change; the same after switching mode with the bar: switch mode, re-focus the wheel (Tab or `focusNode.requestFocus()`), then send the key. One more test: arrows sent while the mode bar's segmented control holds focus change its selection and do not move the wheel (D5).
  - Up, Down, Control+Left, Alt+Left, Meta+Left change nothing and are not consumed (a parent `Focus` with `onKeyEvent` still sees Ctrl+Left; a handled Left is not seen by it).
  - with the date field focused (a `WheelTimeField` in the harness `wrap`), Left moves the caret and does not move the wheel (D5).
  - Hebrew locale: Left still lowers the longitude (L-6).
  - the same keys sent with `platform: 'android'`, `'windows'` and `'linux'` give identical results (D12).
  - a mouse pointer-down inside the start radius gives the wheel focus; a touch does not, and leaves a focused date field focused; in change-date mode a mouse press with half-typed text in the date field applies the typed value and then focuses the wheel; outside the radius nothing changes (D7).
- [ ] **Step 2:** `cd packages/feature_wheel && $HOME/fvm/versions/3.50.0/bin/flutter test test/wheel_keyboard_surface_test.dart`. Expected RED, in two shapes: tests that only send keys fail on their expectation (longitude or moment unchanged); tests that look up `Key('wheel-focus')` or Tab to the wheel fail with "no widget found" or focus not on the wheel.
- [ ] **Step 3 (green):** wrap the surface's child in `Focus(key: Key('wheel-focus'), focusNode:, onKeyEvent:, onFocusChange:)`; own and dispose the `FocusNode` (`debugLabel: 'wheel'`); map keys per D6 to `ref.read(wheelStateProvider.notifier).turnBy(...)` (Left = `+n`, Right = `−n`). Add the private `_takeFocusForMouse(details)` helper of D7 (`_focus.requestFocus()` only when the gesture was allowed, inside the start radius, and `details.kind` is `PointerDeviceKind.mouse`) and call it from `_start` after `cancelSnap()`: inside the change-date branch right after `leaveTextField()` and before its `return`, and in rotate mode before the anchor line.
- [ ] **Step 4:** `cd packages/feature_wheel && $HOME/fvm/versions/3.50.0/bin/flutter test test/wheel_keyboard_surface_test.dart test/wheel_drag_surface_test.dart test/wheel_date_drag_surface_test.dart`, expected `All tests passed!` (the drag is unchanged).
- [ ] **Step 5:** commit `feat(ZOD-WHL-012): move the wheel with the arrow keys`.

### Task 3: The dashed `focus` ring

**Files:** create `packages/feature_wheel/lib/src/canvas/wheel_focus_ring.dart`; modify `wheel_drag_surface.dart`; test `packages/feature_wheel/test/canvas/wheel_focus_ring_test.dart` (new).

- [ ] **Step 1 (red):** tests, failing because the widget does not exist:
  - Mechanism: the `paints` matcher on the render object (`arc(rect:, strokeWidth:, color:)`), or a recording canvas if the matcher cannot count. The arc count is `round(circumference / (dash + gap))`, asserted above 1 and equal to that formula, so one full circle cannot pass. The dash (6) and gap (4) are private named constants in the painter file.
  - the painter draws arcs in `ZodiannSurfaces.focus` (both themes, so the colour is read from the theme, not a literal) with stroke `ZodiannStates.focusRingWidth`, count > 1 (dashed), the same centre as the geometry, radius `ringRadius(signBandOuter) + focusRingGap + focusRingWidth/2`, on desktop and compact tables.
  - the outermost point of the ring lies inside the fitted box on both tables (D9), at the 700x720 harness box and at a small one (120 px wide), so a failure at tiny sizes is visible.
  - on the wheel screen: the ring is absent before focus; present after Tab; absent after focus moves away; absent when focus was taken by a click in touch highlight mode (`FocusManager.instance.highlightStrategy` forced to touch); the ring does not change the canvas's size nor intercept a drag (`IgnorePointer`).
  - `shouldRepaint` is false for equal inputs.
- [ ] **Step 2:** `cd packages/feature_wheel && $HOME/fvm/versions/3.50.0/bin/flutter test test/canvas/wheel_focus_ring_test.dart`. Expected RED: a compile error, the `wheel_focus_ring.dart` import and `WheelFocusRing` do not exist.
- [ ] **Step 3 (green):** implement `WheelFocusRing` per D8 and stack it above the canvas in the surface, visible when `hasFocus && highlightMode == traditional` (listen with `FocusManager.instance.addHighlightModeListener`, removed in `dispose`).
- [ ] **Step 4:** the same command, expected `All tests passed!`; then the whole package (`$HOME/fvm/versions/3.50.0/bin/flutter test`, which covers the surface and fidelity tests, unchanged so no ring in them) and `cd ../.. && $HOME/fvm/versions/3.50.0/bin/dart test test/architecture` from the repo root (the dash and gap are private named constants, which the ARCH-7 dimension scanner accepts).
- [ ] **Step 5:** commit `feat(ZOD-WHL-012): show a dashed focus ring on the wheel`.

### Task 4: Whole-app check, review, verification, records

- [ ] **Step 1:** run `apps/astro_mobile/test/navigation/screen_switch_test.dart` and `app_shell_test.dart` (the files that mount the wheel), and confirm the tab order is sensible with the wheel in it (record it; reordering is ZOD-WHL-025).
- [ ] **Step 2:** one independent review of the whole branch by a fresh reviewer (`requesting-code-review`); fix Important findings test-first.
- [ ] **Step 3:** verify one package at a time (`$HOME/fvm/versions/3.50.0/bin/flutter` and `/bin/dart`; `cd` to each package or the repo root first), recording exit codes, counts and the head commit: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture` at the root; `dart run melos run lint` (pinned SDK `bin` on `PATH`); a format check on the changed files.
- [ ] **Step 4:** update the task file status and notes, `docs/development/TASKS.md`, and `docs/PROGRESS.md` (plan path, decisions D1 to D12, verification with commands and head commit, the dash-pattern design gap, the real-device checks left to ZOD-WHL-025, the open ZOD-WHL-017 play-button repeat note). Add a note to ZOD-WHL-013 that its actions must call `WheelController.turnBy`, and mark the ZOD-WHL-016 and ZOD-WHL-017 wheel-key notes as settled here (D2, D3) in their task files. Keep approval history out of the docs.
- [ ] **Step 5:** push, open the PR, record the PR link in a small follow-up commit.

## Acceptance criteria to tests

| Criterion | Tests |
|---|---|
| Arrows move wheel/date by exactly 1° (10° with Shift), matching the mode | Task 1 (rotate and change-date arithmetic, wrap, clamp, pause); Task 2 (keys, Shift, repeat, mode switch) |
| Focus ring appears per MASTER when the wheel is focused via Tab | Task 3 (token colour and width, dashed, outside the rim, inside the box, Tab shows it, touch does not) |
| Same behavior for a physical or an external Bluetooth keyboard | Task 2 (`platform` variants send identical results; logical keys only, D12); a real Bluetooth keyboard is a device check for ZOD-WHL-025 |

## Risks

- The dash pattern and exact ring offset are not specified in the design reference (D8); the values chosen are a design gap and are recorded as such.
- Where the wheel sits in the tab order depends on the screen's composition (ZOD-WHL-025); this task proves focus reaches it, not its final position.
- `highlightMode` after a mouse click differs by platform (D7); tests force both modes, the device check confirms on a phone with a Bluetooth keyboard.
- A held arrow repeats at the OS rate; in change-date mode this advances one day per repeat with a `goToMoment` reset each time, so the date field rebuilds at that rate. Expected to be cheap; confirm in the app-level run.

## Plan review

### Round 1 (comprehensive; plan at `9e04493`)

**Verdict:** approve after corrections. No Critical finding; nothing needed a product-owner decision.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Steps named no runnable command or expected RED/GREEN output | Applied: pinned-SDK commands and expected failures in every task |
| I2 | Important | A pointer-down requested focus for touch too, taking focus off the date field mid-drag | Applied: mouse only, after `leaveTextField()` (D7, Task 2) |
| I3 | Important | The mode-switch test would send arrows to the segmented control | Applied: re-focus the wheel first, plus a test that the bar keeps its arrows |
| M1 | Minor | Exact float equality at non-representable starts | Applied: multiples of 0.5, else `closeTo` |
| M2 | Minor | Ring test mechanism and dash constants unstated | Applied |
| M3 | Minor | Ring margin test at one size only | Applied: also a 120 px box |
| M4 | Minor | Hand-off notes for ZOD-WHL-013, 016, 017 not placed | Applied: Task 4 Step 4 |
| M5 | Minor | App screen test not named | Applied |

Open items: none.

### Round 2 (focused; revision `9e04493..91e3e94`)

**Verdict:** approve after corrections. Round-1 findings I1 to I3 and M1 to M5 confirmed resolved. No product-owner decision needed.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I4 | Important | The mouse `requestFocus` "after the change-date branch" never runs in change-date mode (the branch returns early) and must follow `leaveTextField()` | Applied: a `_takeFocusForMouse` helper called inside the change-date branch after `leaveTextField()`, and in rotate mode; plus a test that half-typed text is applied before the wheel takes focus |
| M6 | Minor | The root `dart test test/architecture` needs a `cd` back to the root and the pinned `dart` | Applied |

Open items: none.
