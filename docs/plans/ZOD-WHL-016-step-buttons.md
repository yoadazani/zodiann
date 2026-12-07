# ZOD-WHL-016 Back and Forward Step Buttons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the Time panel's back and forward buttons, which move the wheel's moment by one selected step and stop at the supported date range.

**Architecture:** `WheelState` gains the pure query `canStepBy`, and `WheelController.stepBy` does nothing when it is false. A new `WheelTransportRow` composes two `ZodiannIconButton`s, an empty slot for ZOD-WHL-017's play button, and the existing `WheelTimeZoneLabel`. No new provider (ARCH-3).

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, Riverpod, `shared_ui`, `astro_core`, `flutter_test`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-016-build-the-time-panel-back-forward-step-buttons.md`; `assets/zodiann-specification.md` WH-11, L-4; `design-reference/zodiann/MASTER.md` §7.3; `screens/01-zodiac-wheel_desktop_{en,he}_dark.png`; `_source/wheel.html` `.transport`.

**Execution:** sequential, in the current session. Task 2 consumes Task 1's interface.

## Global Constraints

- Branch `task/ZOD-WHL-016-step-buttons`, from `main` @ `74337d6` (holds the merged ZOD-WHL-015, PR #99).
- Call the SDK by path, never through `fvm.bat`: `FLUTTER="$HOME/fvm/versions/3.50.0/bin/flutter"`, `DART="$HOME/fvm/versions/3.50.0/bin/dart"`.
- The supported range comes only from `SupportedDateRange` (`astro_core`); no file restates its dates in `lib/`.
- No new provider in `feature_wheel`; no text or dimension literals in widgets (the `test/architecture` guards).
- Copy (kit.js): EN `Back`, `Forward`; HE `אחורה`, `קדימה`.
- Sizes: buttons `ZodiannSize.iconButton` (46), play slot `ZodiannSize.playButton` (48), gaps `ZodiannSpace.s3` (12).

## Decisions

- **D1 Range edge (product owner):** a button is disabled when its next step would leave the supported range; playback (ZOD-WHL-017) stops there too. A step is never shortened. This replaces the "no date-range limit" part of ZOD-WHL-015's decision (b); `setMoment` stays unlimited.
- **D2:** the limit is enforced inside `stepBy` as well as shown on the button, so two activations before a rebuild, and later playback or keys, cannot pass the edge. A step is allowed when its **target** is inside the range, wherever it starts.
- **D3:** this task builds the whole transport row except play: an empty 48 × 48 slot holds play's place, so forward is already where the design puts it. ZOD-WHL-017 replaces the slot. The zone label goes at the row's end (its hand-off from ZOD-WHL-014).
- **D4:** the row is an ordinary `Row` following the ambient direction. With `iconBack()` / `iconFwd()` that puts back on the right, pointing right, in Hebrew (L-4).
- **D5:** with invalid typed text in the date field, a step moves from the last valid moment and the field keeps the typed text and its error (existing ZOD-WHL-014 behaviour, D8 there). The field is not changed.

## Review Focus

1. The user types a date and taps forward without pressing Enter: the result is the typed time plus one step, not one or the other.
2. At the range edge, the step size changes which buttons are enabled (30 days disabled, Hour still enabled).
3. Several quick activations near the edge never cross it.
4. A narrow phone, large text and a long zone name: the buttons keep their size and nothing overflows.
5. A keyboard user: Enter and Space step once each; a disabled button is not focusable.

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
- [ ] **Step 5: Commit** `feat(ZOD-WHL-016): stop a step at the supported range`.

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
- Consumes: Task 1; `ZodiannIconButton(icon:, semanticLabel:, onPressed:, variant: ZodiannIconButtonVariant.boxed)`; `iconBack()`, `iconFwd()`; `WheelTimeZoneLabel()`.
- Produces: `class WheelTransportRow extends ConsumerWidget` (`const WheelTransportRow({super.key})`); l10n getters `wheelTimeStepBack`, `wheelTimeStepForward`.
- Harness: `Future<void> pumpTransport(WidgetTester tester, {DateTime? initial, Locale locale, double width = 428, double screen = 1440, double textScale = 1, String zoneName = 'Asia/Jerusalem'})` mounts `WheelTimeField`, `WheelStepControl`, `WheelTransportRow` in a `width`-wide column at the top left, with the clock at `initial ?? testMoment`, the zone `FixedOffsetTimeZone(120)`, and the theme setup of `step_harness.dart`. `WheelState transportState(WidgetTester)`.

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
  // center('אחורה').dx > center('קדימה').dx; icons chevR and chevL;
  // tapping 'אחורה' gives testMoment - 24 h.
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

testWidgets('invalid typed text stays; the step moves the last moment', (
  tester,
) async {
  // enterText 'abc'; tap Forward: testMoment + 24 h, field still 'abc',
  // the format error is shown.
});

testWidgets('Tab reaches the buttons; Enter and Space step once', (tester) async {
  // Focus Back by keyboard: Enter: -24 h; Space: -48 h in total.
  // With initial: start, Tab never focuses Back.
});

testWidgets('the zone label ends the row', (tester) async {
  // The label's text names Asia/Jerusalem and UTC+2.
});

for (final language in const ['en', 'he']) {
  testWidgets('narrow, large text, long zone name, $language', (tester) async {
    // screen 320, width 280, textScale 2, zoneName
    // 'America/Argentina/Buenos_Aires': takeException() is null; each button's
    // box is 46 x 46; the label's rect lies inside the row's.
  });
}
```

If "typed text is applied first" fails, the field's commit runs after the tap: stop and report it before changing `WheelTimeField`.

- [ ] **Step 3: Write the failing fidelity test** (`loadWheelMediumFonts`, as the step control's does). Boxes are each button's `DecoratedBox`, relative to the row's left and top; tolerance 1.

| | back left, right | forward left, right | label |
|---|---|---|---|
| EN | 0, 46 | 118, 164 | text right edge = 428 |
| HE | 382, 428 | 264, 310 | text left edge = 0 |

Also assert the row is 48 high, each box 46 high and centred (top 1), and no `ZodiannIconButton` overlaps x 58 to 106 (EN) or 322 to 370 (HE), the play slot. Label edges are read from the painted line boxes (`RenderParagraph.getBoxesForSelection`), not the widget rect, which fills the remaining width.

- [ ] **Step 4: Run, expect failure** (`WheelTransportRow` is not defined):
  `cd packages/feature_wheel && "$FLUTTER" test test/time/wheel_transport_row_test.dart test/time/wheel_transport_row_fidelity_test.dart`
- [ ] **Step 5: Implement** `WheelTransportRow`: `Row` of back, gap, `SizedBox.square(dimension: ZodiannSize.playButton)` (commented as ZOD-WHL-017's slot), gap, forward, gap, `Expanded(child: WheelTimeZoneLabel())`. Each button watches `wheelStateProvider.select((s) => s.canStepBy(∓1))` and passes `null` for `onPressed` when false; otherwise it calls `stepBy(∓1)`. Add the label's `textAlign` and the export.
- [ ] **Step 6: Run the package and the checks, expect pass**
  - `cd packages/feature_wheel && "$FLUTTER" test` and `"$FLUTTER" analyze`
  - from the root, one at a time: `"$DART" run tool/check_l10n.dart`, `"$DART" test test/architecture`, `"$DART" format --output=none --set-exit-if-changed packages/feature_wheel packages/shared_ui`
  - `cd packages/shared_ui && "$FLUTTER" test`
- [ ] **Step 7: Commit** `feat(ZOD-WHL-016): add the back and forward step buttons`.

---

## After implementation

Independent whole-branch code review, then verification, then documentation:

- ZOD-WHL-016: tick criteria 1 and 2 as host-verified, not on a device (nothing mounts the row before ZOD-WHL-025).
- ZOD-WHL-015: tick criterion 2 and set it Done (task file, `TASKS.md`).
- Hand-off notes: ZOD-WHL-017 (replace the 48 px slot in `WheelTransportRow`; stop playback when `canStepBy(1)` is false); ZOD-WHL-025 (place `WheelTransportRow` under `WheelStepControl`; it already holds the zone label; do not ship the empty play slot without ZOD-WHL-017).
- `docs/PROGRESS.md`: plan path, D1 and D2 as Technical Decisions, verification results, Git State.

## Out of scope

Play and pause (ZOD-WHL-017), the Time panel's layout and mounting (ZOD-WHL-025), keyboard shortcuts on the wheel (ZOD-WHL-012), repeat on long press (not in the specification or the design).
