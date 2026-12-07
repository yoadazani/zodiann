# ZOD-WHL-016 Back and Forward Step Buttons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the Time panel's back and forward buttons, which move the wheel's moment by one selected step and stop at the supported date range.

**Architecture:** `WheelState` gains the pure query `canStepBy`, and `WheelController.stepBy` does nothing when it is false. A new `WheelTransportRow` composes two `ZodiannIconButton`s, an empty slot for ZOD-WHL-017's play button, and the existing `WheelTimeZoneLabel`. No new provider (ARCH-3).

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, Riverpod, `shared_ui`, `astro_core`, `flutter_test`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-016-build-the-time-panel-back-forward-step-buttons.md`; `assets/zodiann-specification.md` WH-11, L-4; `design-reference/zodiann/MASTER.md` §7.3; `screens/01-zodiac-wheel_desktop_{en,he}_dark.png`; `_source/wheel.html` `.transport`.

**Execution:** sequential, in the current session. Task 2 consumes Task 1's interface.

## Global Constraints

- Branch `task/ZOD-WHL-016-step-buttons`, from `main` @ `74337d6` (holds the merged ZOD-WHL-015, PR #99).
- Call the SDK by path, never through `fvm.bat`: `FLUTTER="$HOME/fvm/versions/3.50.0/bin/flutter"`, `DART="$HOME/fvm/versions/3.50.0/bin/dart"` (set them again in each new shell).
- Before each commit, from the root: `PATH="$HOME/fvm/versions/3.50.0/bin:$PATH" "$DART" run melos run lint`, exit 0 (it covers analyze, format and the generated l10n for every package). Never combine that `PATH` with `fvm.bat`.
- The supported range comes only from `SupportedDateRange` (`astro_core`); no file restates its dates in `lib/`.
- No new provider in `feature_wheel`; no text or dimension literals in widgets (the `test/architecture` guards).
- Copy (kit.js): EN `Back`, `Forward`; HE `אחורה`, `קדימה`.
- Sizes: buttons `ZodiannSize.iconButton` (46), play slot `ZodiannSize.playButton` (48), gaps `ZodiannSpace.s3` (12).

## Decisions

- **D1 Range edge (product owner):** a button is disabled when its next step would leave the supported range; playback (ZOD-WHL-017) stops there too. A step is never shortened. This replaces the "no date-range limit" part of ZOD-WHL-015's decision (b); `setMoment` stays unlimited.
- **D2:** the limit is enforced inside `stepBy` as well as shown on the button, so two activations before a rebuild, later playback, or anything else that calls `stepBy`, cannot pass the edge. A step is allowed when its **target** is inside the range, wherever it starts.
- **D3:** this task builds the whole transport row except play: an empty 48 × 48 slot holds play's place, so forward is already where the design puts it. ZOD-WHL-017 replaces the slot. The zone label goes at the row's end (its hand-off from ZOD-WHL-014).
- **D4:** the row is an ordinary `Row` following the ambient direction. With `iconBack()` / `iconFwd()` that puts back on the right, pointing right, in Hebrew (L-4).
- **D5:** with invalid typed text in the date field, a step moves from the last valid moment and the field keeps the typed text and its error (existing ZOD-WHL-014 behaviour, D8 there). The field is not changed.
- **D6:** typed text is applied before the step however the button is activated. A screen-reader tap sends no pointer event, so the button itself leaves the focused text field first. A button that is disabled when pressed does not step, even if the press commits typed text that would enable it.
- **D7:** a button that becomes disabled while it has keyboard focus hands it to a node on the gap after Back, which is not a Tab stop and does nothing when activated. Focus therefore does not jump to the step control (where the next Enter would change the step), and Tab and Shift+Tab continue from the row.

## Review Focus

1. The user types a date and taps forward without pressing Enter: the result is the typed time plus one step, not one or the other, also for a screen-reader tap.
2. At the range edge, the step size changes which buttons are enabled (30 days disabled, Hour still enabled).
3. Several quick activations near the edge never cross it.
4. A narrow phone, large text and a long zone name: the buttons keep their size and nothing overflows.
5. A keyboard user: Enter and Space step once each; a disabled button is not focusable; reaching the edge does not move focus onto another control.

---

### Task 1: The range-limited step

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`
- Test: `packages/feature_wheel/test/state/wheel_state_test.dart`

**Interfaces:**
- Consumes: `SupportedDateRange.classify(DateTime)`, `SupportedRangeSide`, `.start`, `.end` (`astro_core`; import with `show`).
- Produces: `bool WheelState.canStepBy(int units)`; `void WheelController.stepBy(int units)` (unchanged signature, now a no-op when `canStepBy(units)` is false).

- [ ] **Step 1: Write the failing tests**, in the existing step group, using its `fixedClock`, `controller`, `state` helpers. `hour` is `const Duration(hours: 1)`.

```dart
test('a step may land on either end of the supported range', () {
  final c = fixedClock();
  controller(c).setStep(WheelStep.hour);
  controller(c).setMoment(SupportedDateRange.start.add(hour));
  expect(state(c).canStepBy(-1), isTrue);
  controller(c).stepBy(-1);
  expect(state(c).moment, SupportedDateRange.start);
  expect(state(c).canStepBy(-1), isFalse);
  expect(state(c).canStepBy(1), isTrue);
  controller(c).setMoment(SupportedDateRange.end.subtract(hour));
  controller(c).stepBy(1);
  expect(state(c).moment, SupportedDateRange.end);
  expect(state(c).canStepBy(1), isFalse);
});

test('a step that would leave the range does nothing', () {
  // Day step from start + 1 h and from end - 1 h: canStepBy(∓1) is false,
  // stepBy(∓1) leaves the moment and notifies no listener.
});

test('the step size decides what is allowed', () {
  // At start + 1 h: Day, canStepBy(-1) false; setStep(hour), true.
});

test('repeated steps stop at the edge', () {
  // Hour step from start + 2 h: five stepBy(-1) end at exactly start.
});

test('from outside the range only a step that lands inside is taken', () {
  // Hour step: at start - 1 h, canStepBy(1) true and canStepBy(-1) false;
  // at start - 2 h, canStepBy(1) false.
});
```

- [ ] **Step 2: Run, expect failure** (`canStepBy` is not defined):
  `cd packages/feature_wheel && "$FLUTTER" test test/state/wheel_state_test.dart`
- [ ] **Step 3: Implement** `canStepBy` as `classify(moment.add(step.length * units)) == SupportedRangeSide.inside`; make `stepBy` return early when it is false; replace its "No supported-range limit" doc comment with the rule.
- [ ] **Step 4: Run, expect all pass** (same command, including the existing `stepBy` tests).
- [ ] **Step 5: Lint (Global Constraints), then commit** `feat(ZOD-WHL-016): stop a step at the supported range`.

---

### Task 2: The transport row

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_transport_row.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export it)
- Modify: `packages/feature_wheel/lib/src/time/wheel_time_zone_label.dart` (`textAlign: TextAlign.end`, kit `.tz`; the doc comment's placement sentence)
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, and the generated `zodiann_localizations*.dart`
- Create: `packages/feature_wheel/test/support/transport_harness.dart`
- Test: `packages/feature_wheel/test/time/wheel_transport_row_test.dart`, `wheel_transport_row_fidelity_test.dart`

**Interfaces:**
- Consumes: Task 1; `ZodiannIconButton(icon:, semanticLabel:, onPressed:, focusNode:, variant: ZodiannIconButtonVariant.boxed)`; `iconBack()`, `iconFwd()`; `WheelTimeZoneLabel()`.
- Produces: `class WheelTransportRow extends ConsumerStatefulWidget` (`const WheelTransportRow({super.key})`); l10n getters `wheelTimeStepBack`, `wheelTimeStepForward`.
- Harness: `Future<void> pumpTransport(WidgetTester tester, {DateTime? initial, Locale locale, double width = 428, double screen = 1440, double textScale = 1, String zoneName = 'Asia/Jerusalem'})` mounts `WheelTimeField`, `WheelStepControl`, `WheelTransportRow` in a `width`-wide column at the top left, with the clock at `initial ?? testMoment`, the zone `FixedOffsetTimeZone(120)`, and the theme setup of `step_harness.dart`. The view is `Size(screen, 2000)`, not `step_harness.dart`'s 900 high: at 254 px and text scale 2 the three widgets are about 974 px tall in Hebrew, and the harness column would overflow. `WheelState transportState(WidgetTester)`.

- [ ] **Step 1: Add the two strings** to both ARB files (with `@` descriptions in EN), then `cd packages/shared_ui && "$FLUTTER" gen-l10n`.
- [ ] **Step 2: Write the harness and the failing tests.** `_button(label)` finds the `ZodiannIconButton` with that `semanticLabel`.

```dart
for (final step in WheelStep.values) {
  testWidgets('each tap moves exactly one ${step.name}', (tester) async {
    // select via the controller's setStep; tap Forward: testMoment + step.length;
    // tap Back twice: testMoment - step.length. Pointer longitude stays 0.
  });
}

testWidgets('choosing another step changes what a tap moves', (tester) async {
  // Forward (Day): +24 h; tap the 'Hour' segment; Forward: +25 h in total.
});

testWidgets('English: back is on the left and points left', (tester) async {
  // center(Back).dx < center(Forward).dx; Back's ZodiannIcon.icon is
  // ZodiannIcons.chevL, Forward's is chevR.
});

testWidgets('Hebrew: back is on the right, points right and goes back', (
  tester,
) async {
  // center(_button('אחורה')).dx > center(_button('קדימה')).dx; icons chevR
  // and chevL; tapping 'אחורה' gives testMoment - 24 h.
});

testWidgets('at the first supported moment Back is disabled', (tester) async {
  // initial: SupportedDateRange.start.
  expect(tester.getSemantics(find.bySemanticsLabel('Back')),
      isSemantics(label: 'Back', isButton: true,
          hasEnabledState: true, isEnabled: false));
  // tapping it leaves the moment; Forward is enabled and works, after which
  // Back is enabled again.
});

testWidgets('at the last supported moment Forward is disabled', (tester) async {
  // initial: SupportedDateRange.end; same checks mirrored.
});

testWidgets('the step control changes which buttons are enabled', (tester) async {
  // initial: start + 1 h: Back disabled on Day; tap 'Hour': enabled.
});

testWidgets('typed text is applied first, then the step', (tester) async {
  // enterText(field, '15/03/2027 08:00') without submitting; tap Forward.
  // expect moment == DateTime.utc(2027, 3, 16, 6), field '16/03/2027 08:00'.
});

testWidgets('a screen-reader tap applies typed text first', (tester) async {
  // ensureSemantics(); enterText(field, '15/03/2027 08:00');
  // tester.semantics.tap(find.semantics.byLabel('Forward')); pumpAndSettle().
  // expect moment == DateTime.utc(2027, 3, 16, 6), field '16/03/2027 08:00'.
});

testWidgets('a button disabled when pressed does not step', (tester) async {
  // initial: start; enterText '15/03/2027 08:00'; tap Back:
  // moment == DateTime.utc(2027, 3, 15, 6).
});

testWidgets('invalid typed text stays; the step moves the last moment', (
  tester,
) async {
  // enterText 'abc'; tap Forward: testMoment + 24 h, field still 'abc',
  // the format error is shown.
});

testWidgets('Tab reaches the buttons; Enter and Space step once', (tester) async {
  // Send Tab until the focused node's ZodiannIconButton ancestor is Back, at
  // most 20 times. Enter: -24 h; Space: -48 h in total.
  // With initial: start, send 20 Tabs: Back is never focused.
});

testWidgets('reaching the edge by keyboard leaves nothing armed', (tester) async {
  // initial: start + 24 h; reach Back with Tab, as in the test above (not
  // requestFocus, which leaves no earlier focus to fall back to); Enter
  // twice, pumping after each. expect the primary focus has no
  // WheelStepControl ancestor, moment == SupportedDateRange.start,
  // step == WheelStep.day.
});

testWidgets('the zone label ends the row', (tester) async {
  // The label's text names Asia/Jerusalem and UTC+2.
});

for (final language in const ['en', 'he']) {
  testWidgets('narrow, large text, long zone name, $language', (tester) async {
    // screen 320, width 254 (the panel body there), textScale 2, zoneName
    // 'America/Argentina/Buenos_Aires': takeException() is null; each button's
    // box is 46 x 46.
  });
}
```

If either typed-text test still fails after Step 5, stop and report it before changing `WheelTimeField`.

- [ ] **Step 3: Write the failing fidelity test** (`loadWheelMediumFonts`, as the step control's does). Boxes are each button's `DecoratedBox`, relative to the row's left and top; tolerance 1.

| | back left, right | forward left, right | label |
|---|---|---|---|
| EN | 0, 46 | 118, 164 | text right edge = 428 |
| HE | 382, 428 | 264, 310 | text left edge = 0 |

Also assert the row is 48 high, each box 46 high and centred (top 1), and no `ZodiannIconButton` overlaps x 58 to 106 (EN) or 322 to 370 (HE), the play slot. Label edges are read from the painted line boxes (`RenderParagraph.getBoxesForSelection`), not the widget rect, which fills the remaining width.

- [ ] **Step 4: Run, expect failure** (`WheelTransportRow` is not defined):
  `cd packages/feature_wheel && "$FLUTTER" test test/time/wheel_transport_row_test.dart test/time/wheel_transport_row_fidelity_test.dart`
- [ ] **Step 5: Implement** `WheelTransportRow`: `Row` of back, gap, `SizedBox.square(dimension: ZodiannSize.playButton)` (commented as ZOD-WHL-017's slot), gap, forward, gap, `Expanded(child: WheelTimeZoneLabel())`. Each button watches `wheelStateProvider.select((s) => s.canStepBy(∓1))` and passes `null` for `onPressed` when false; otherwise it calls `stepBy(∓1)`. Add the label's `textAlign` and the export.
  - Before `stepBy`, if the primary focus is inside a text field (`primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null`), call `unfocus()` on it and then `FocusManager.instance.applyFocusChangesIfNeeded()`, so the field commits first (D6).
  - Each button gets its own `FocusNode`, disposed with the row. The row `ref.listen`s each `canStepBy` and calls `unfocus()` on that button's node when it turns false while the node has focus (D7).
- [ ] **Step 6: Run the tests and lint, one at a time, expect pass**
  - `cd packages/feature_wheel && "$FLUTTER" test`
  - `cd packages/shared_ui && "$FLUTTER" test`
  - from the root: `"$DART" test test/architecture`, then lint (Global Constraints)
- [ ] **Step 7: Commit** `feat(ZOD-WHL-016): add the back and forward step buttons`.

---

## After implementation

Independent whole-branch code review, then verification, then documentation:

- ZOD-WHL-016: tick criteria 1 and 2 as host-verified, not on a device (nothing mounts the row before ZOD-WHL-025); set its status (task file, `TASKS.md`).
- ZOD-WHL-015: tick criterion 2 and set it Done (task file, `TASKS.md`).
- Hand-off notes:
  - ZOD-WHL-017: replace the 48 px slot in `WheelTransportRow`; stop playback when `canStepBy(1)` is false.
  - ZOD-WHL-025: place `WheelTransportRow` under `WheelStepControl` (it already holds the zone label); do not ship the empty play slot without ZOD-WHL-017; keep at least 4 px unclipped around the row for the focus ring; with large text and a long zone name the label wraps into a tall narrow column, without overflow, and no design covers this.
  - ZOD-WHL-011 and ZOD-WHL-012: `setMoment` applies no date-range limit; decide the edge there.
- `docs/PROGRESS.md`: plan path, D1 and D2 as Technical Decisions with the ZOD-WHL-015 decision (b) there amended, verification results, Git State.

## Out of scope

Play and pause (ZOD-WHL-017), the Time panel's layout and mounting (ZOD-WHL-025), keyboard shortcuts on the wheel (ZOD-WHL-012), repeat on long press (not in the specification or the design).

## Plan review

### Round 1: approve after corrections

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| I1 | Important | A screen-reader tap stepped before the typed text was applied, and the step was later lost | Applied (D6, test, Step 5) |
| I2 | Important | A focused button that disabled handed focus to the step control; the next Enter changed the step | Applied (D7, test, Step 5, Review Focus 5) |
| I3 | Important | The lint gate was missing before the commits | Applied (Global Constraints, Tasks 1 and 2) |
| M1 | Minor | Pressing a disabled button with typed text was undefined | Applied (D6, test) |
| M2 | Minor | Narrow test width wrong and one assertion could not fail | Applied (254 px, assertion removed, ZOD-WHL-025 note) |
| M3 | Minor | Keyboard test had no method | Applied |
| M4 | Minor | Hebrew finder and shell variables unclear | Applied |
| M5 | Minor | D2 claimed keys; no ZOD-WHL-011 / 012 hand-off | Applied |
| M6 | Minor | Task status and amended decision not listed in records | Applied |

### Round 2 (focused): approve after corrections

Round 1 findings confirmed resolved; the lint command was run as written and exits 0.

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| I4 | Important | The narrow Hebrew test would overflow the 900 px harness view with a correct row | Applied (harness view 2000 high) |
| I5 | Important | The D7 test could pass without D7 if focus was requested directly | Applied (reach Back by Tab, assert where focus is) |

Open items: none. The two round 2 corrections are test wording only and were not re-reviewed.
