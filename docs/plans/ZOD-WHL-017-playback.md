# ZOD-WHL-017 Automatic Playback Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the Time panel's play/pause button, which moves the wheel's moment forward by one selected step every 110 ms and stops at the range edge, on leaving the wheel screen and when the app goes to the background.

**Architecture:** `WheelState` gains `playing`; `WheelController` owns one periodic timer (`play` / `pause`), so no new provider (ARCH-3). `shared_ui` gains `ZodiannPlayButton`, which `WheelTransportRow` puts in its empty slot. The app layer pauses playback through a small widget in `ZodiannApp`, because `feature_wheel` never imports the app layer and `wheelStateProvider` outlives the screen.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, Riverpod 3.5, `shared_ui`, `go_router`, `flutter_test`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-017-build-automatic-playback-play-pause.md`; `assets/zodiann-specification.md` WH-11, WH-12, NFR-X6; `design-reference/zodiann/MASTER.md` §7.3, §12; `_source/kit.css` `.play`, `.play.on`; `_source/wheel.html` `.transport`; `screens/01-zodiac-wheel_desktop_{en,he}_dark.png`.

**Execution:** sequential, in the current session. Each task consumes the one before it.

## Global Constraints

- Branch `task/ZOD-WHL-017-playback`, from `main` @ `8dda5ea` (holds the merged ZOD-WHL-016, PR #100).
- Call the SDK by path, never through `fvm.bat`: `FLUTTER="$HOME/fvm/versions/3.50.0/bin/flutter"`, `DART="$HOME/fvm/versions/3.50.0/bin/dart"` (set them again in each new shell).
- Before each commit, from the root: `PATH="$HOME/fvm/versions/3.50.0/bin:$PATH" "$DART" run melos run lint`, exit 0. Never combine that `PATH` with `fvm.bat`.
- Run one package's tests at a time. Run `test/architecture` with `"$DART" test test/architecture`, never `flutter test`.
- The interval is exactly 110 ms, with no easing between steps (MASTER §12).
- No new provider in `feature_wheel`; no text or dimension literals in widgets (the `test/architecture` guards).
- Copy: EN `Play`, `Pause`; HE `ניגון`, `השהיה`.
- Look (kit.css): 48 px circle. Idle: `accent` fill, glyph `onAccent`. Playing: no fill, 1.5 px `accent` border, glyph `accentStrong`. Glyph 20 px (`ZodiannIcons.play` / `pause`).
- Commit messages: `<type>(ZOD-WHL-017): <summary>`, with the environment's attribution trailer.

## Decisions

- **D1 Where playback lives:** `playing` in `WheelState`, the timer in `WheelController`, cancelled in `ref.onDispose`. A timer in the row's `State` would stop by itself on leaving but would tie playback to the row staying mounted.
- **D2 Ticks:** the first step is 110 ms after `play`, not at once. A tick calls `stepBy(1)` and pauses in the same tick if the next step would leave the range. A tick never touches keyboard focus.
- **D3 Range edge:** playback stops on the last full step (ZOD-WHL-016 decision). The button is enabled while playing or while `canStepBy(1)`; otherwise disabled.
- **D4 Other controls:** Back, Forward, Now, a typed date, a step-size change and a rotate drag do not stop playback; it continues from the new state. The timer is not restarted.
- **D5 Date field while playing:** a focused field keeps its text and cursor (a tick must not overwrite them); it catches up when it loses focus or when playback stops (untouched text only; typed text is kept). Typed text still applies on Enter or leaving. Focused but untouched text is never applied.
- **D6 Press:** a press first leaves a focused text field (which applies typed text), as the step buttons do.
- **D7 Label:** the accessible name is the action: `Play` when idle, `Pause` while playing.
- **D8 Leaving:** the app pauses playback when the active route is not the wheel, and when the app is hidden (`AppLifecycleListener.onHide`; `inactive` alone, such as a pulled notification shade, does not pause). Playback never resumes by itself. The open drawer is not a screen change.
- **D9 Reduced motion:** nothing to switch off. Steps and the button's two looks are already instant; only the shared hover easing animates, and it honours the setting.
- **D10 Focus:** a play button that disables while focused hands the focus to the row's resting node, as the step buttons do.

## Review Focus

1. The user puts the cursor in the date field while it is playing and types: ticks must not move the cursor or replace the typed text, and leaving an untouched field must not jump back in time.
2. Pressing play twice quickly, or play on an already playing controller: one timer, one step per 110 ms.
3. Playback reaches the end of 2100 with the button focused: it stops, nothing is armed, Tab continues from the row.
4. A typed date or a larger step puts the next step out of range mid-playback: it stops at the next tick without moving.
5. The app is backgrounded and returned to: the date is where it was left and the button shows play.

---

### Task 1: The playback state and timer

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`
- Test: create `packages/feature_wheel/test/state/wheel_playback_test.dart`

**Interfaces:**
- Consumes: `WheelState.canStepBy`, `WheelController.stepBy`, `wheelClockProvider`, `SupportedDateRange`.
- Produces: `bool WheelState.playing` (constructor default `false`, in `copyWith`, `==`, `hashCode`); `static const Duration WheelController.playbackInterval` (110 ms); `void WheelController.play()`; `void WheelController.pause()`.

- [ ] **Step 1: Write the failing tests.** Use `testWidgets` (no widget needed; `tester.pump(d)` drives the timer) with a `ProviderContainer` whose `wheelClockProvider` returns `testMoment`; every test that plays ends with `pause()`, in a `try` / `finally` (`addTearDown` runs after the pending-timer check), except the disposal test.

```dart
testWidgets('one step every 110 ms, the first after 110 ms', (tester) async {
  controller.play();
  expect(state().playing, isTrue);
  expect(state().moment, testMoment);
  await tester.pump(const Duration(milliseconds: 109));
  expect(state().moment, testMoment);
  await tester.pump(const Duration(milliseconds: 1));
  expect(state().moment, testMoment.add(const Duration(hours: 24)));
  for (var i = 0; i < 3; i++) {
    await tester.pump(WheelController.playbackInterval);
  }
  expect(state().moment, testMoment.add(const Duration(hours: 96)));
  controller.pause();
});
```

  Further tests, same style:
  - `pause stops the ticks`: after `pause()`, `playing` is false and five intervals move nothing.
  - `play twice is one timer`: `play(); play();` then one interval moves exactly one step.
  - `it stops on the last full step`: hour step from `SupportedDateRange.end - 2 h 30 min`; after two intervals the moment is `end - 30 min` and `playing` is false (set in the second tick, no third needed).
  - `play does nothing when no step fits`: at `SupportedDateRange.end`, `play()` leaves `playing` false.
  - `a step that stops fitting ends playback without moving`: playing at `end - 2 h` with the hour step, `setStep(WheelStep.day)`; one interval leaves the moment and `playing` is false.
  - `other changes keep playing`: `setMoment`, `setNow`, `stepBy(-1)`, `setStep`, `setPointerLongitude` each leave `playing` true, and the next tick steps from the new moment by the new step.
  - `disposing the container cancels the timer`: `play()`, `container.dispose()`, no `pause()`; the test ends with no pending-timer failure.
  - `play after pause resumes`: play, one interval, pause, play; nothing moves at once, and one interval later exactly one more step. The same after an automatic stop: `setMoment` back inside the range, `play()`, it ticks.
  - `a change does not restart the timer`: make each of those changes 50 ms into an interval; the next step arrives 60 ms later (the original boundary), not 110 ms after the change.
  - In `copyWith` / equality: two states that differ only in `playing` are unequal.

- [ ] **Step 2: Run** `cd packages/feature_wheel && "$FLUTTER" test test/state/wheel_playback_test.dart`. Expected: FAIL to compile (`play` is not defined).
- [ ] **Step 3: Implement** the interface above. `build()` registers `ref.onDispose` for the timer. `pause()` is a no-op when not playing. Update the class comments to say the state also holds whether it is playing.
- [ ] **Step 4: Run** the new file and `test/state/wheel_state_test.dart`. Expected: PASS.
- [ ] **Step 5: Lint, commit** `feat(ZOD-WHL-017): add playback to the wheel state`.

### Task 2: The play button component and its strings

**Files:**
- Create: `packages/shared_ui/lib/src/widgets/zodiann_play_button.dart`
- Modify: `packages/shared_ui/lib/shared_ui.dart` (export), `lib/src/theme/tokens/zodiann_dimensions.dart`, `lib/l10n/app_en.arb`, `app_he.arb` (and regenerate with `"$FLUTTER" gen-l10n` in the package)
- Test: create `packages/shared_ui/test/widgets/play_button_test.dart`; modify `test/theme/dimensions_test.dart`, `test/l10n/screen_copy_test.dart`

**Interfaces:**
- Consumes: `ZodiannPressable` (`onPressed`, `semanticLabel`, `focusNode`, `focusRingRadius`), `ZodiannSurfaces.accent / accentStrong / onAccent`, `ZodiannSize.playButton`, `ZodiannSize.icon`.
- Produces: `const ZodiannPlayButton({Key? key, required bool playing, required String semanticLabel, required VoidCallback? onPressed, FocusNode? focusNode})`; `ZodiannSize.playRing = 1.5`; l10n getters `wheelTimePlay`, `wheelTimePause`.

- [ ] **Step 1: Write the failing tests.** In both themes:
  - idle: the 48 × 48 circle is filled `accent`, has no border, and holds `ZodiannIcons.play` at 20 px in `onAccent`;
  - playing: no fill, `Border.all(color: accent, width: 1.5)`, circle shape, `ZodiannIcons.pause` in `accentStrong`;
  - a tap calls `onPressed` once; Enter and Space too;
  - `onPressed: null`: semantics say disabled and the tap does nothing;
  - the semantics node is a button named `semanticLabel`, with no toggled state;
  - the keyboard focus ring painter has `radius: 24`.
  In `dimensions_test.dart` add `'playRing': (ZodiannSize.playRing, 1.5)` and pin it to kit.css `.play.on` the way `radioDotBorder` is pinned.
  In `screen_copy_test.dart` add `'play': (l) => l.wheelTimePlay` to `_keys` after `'d30'` (kit.js has it in both languages), and a test `the pause label reads as written` that pins `wheelTimePause` to `Pause` / `השהיה`, commented as not in the kit, like `wheelPositionNone`. Extend the file's header comment to name the Time panel's play button (ZOD-WHL-017).
- [ ] **Step 2: Run** the three test files in `packages/shared_ui`. Expected: FAIL to compile.
- [ ] **Step 3: Implement** the widget on `ZodiannPressable`, passing `focusRingRadius: ZodiannSize.playButton / 2` (a token expression, not the literal 24; the `no_magic_dimensions` guard does not scan this parameter), with a doc comment naming the kit classes and the ≥ 4 px unclipped focus-ring space; add the token and the two ARB entries with `@` descriptions (`The accessible name of the Time panel's play button when playback is stopped.` / `… while playback is running.`).
- [ ] **Step 4: Run** `"$FLUTTER" test` in `packages/shared_ui`. Expected: PASS.
- [ ] **Step 5: Lint, commit** `feat(ZOD-WHL-017): add the play button component`.

### Task 3: Wire the button into the transport row

**Files:**
- Modify: `packages/feature_wheel/lib/src/time/wheel_transport_row.dart`, `lib/src/time/wheel_time_field.dart`
- Test: `packages/feature_wheel/test/time/wheel_transport_row_test.dart`, `wheel_transport_row_fidelity_test.dart`, `wheel_time_field_test.dart`; create `test/time/wheel_playback_screen_test.dart`

**Interfaces:**
- Consumes: Task 1's `playing` / `play` / `pause`; Task 2's `ZodiannPlayButton` and strings; `pumpTransport`, `FakePort`, `readoutText`.
- Produces: no new public API.

- [ ] **Step 1: Write the failing tests.** While playing, never call `pumpAndSettle`; use `pump()` after a press and `pump(WheelController.playbackInterval)` per step. Each test that leaves playback running pauses it before ending.

  Row (`wheel_transport_row_test.dart`):
  - update the existing helpers for the new Tab stop: `_focusedButton()` returns the `semanticLabel` of the focused `ZodiannIconButton` **or** `ZodiannPlayButton` (`ZodiannPressable` is not exported), and add a play-button finder for taps;
  - update the existing test `after the first edge, Tab goes on to Forward` (EN and HE): one Tab now reaches `Play` / `ניגון`, a second reaches Forward;
  - a press on `Play` starts: the label becomes `Pause`, one interval moves one step; a press on `Pause` stops and the label returns to `Play`;
  - Hebrew: `ניגון` then `השהיה`;
  - typed `15/03/2027 08:00` without Enter, then `Play`: after one interval the moment is `DateTime.utc(2027, 3, 16, 6)` (also by a screen-reader tap);
  - Back and Forward while playing step and keep playing;
  - at `SupportedDateRange.end` the play button is disabled;
  - pump from `SupportedDateRange.end - 1 day` with `after:` an `After` button; Tab to `Play`, Enter, pump one interval: Play is disabled, and the primary focus is inside no `ZodiannIconButton`, `ZodiannPlayButton` or `WheelStepControl`; Enter changes neither moment nor step; exactly one Tab then focuses `After` (`primaryFocus?.context?.findAncestorWidgetOfExactType<ZodiannButton>()?.label`; do not use `_tabTo`). In a second run, exactly one Shift+Tab from the resting point reaches `Back`.

  Fidelity: the play button's circle is `Rect.fromLTWH(slotLeft, 0, 48, 48)` (x 58 EN, 322 HE, ± 1); keep the buttons' no-overlap check against it. Add `Play` to the narrow large-text test's size check (48 × 48).

  Date field (`wheel_time_field_test.dart` or the playback file, with `pumpTransport`; start playback with `play()` on the controller from the `ProviderScope` container, since a press on Play leaves the field):
  - focus the field, set the cursor in the middle, play: after three intervals the text and selection are unchanged while the moment has moved three steps; unfocus: the moment is not set back, and the field shows the current moment;
  - focus, type a new valid value while playing, wait two intervals: the typed text stays; submit: the moment is the typed value and the next tick steps from it;
  - not focused: the field text follows each tick;
  - focused and untouched at `SupportedDateRange.end - 1 day`, `play()`, one interval: playback has stopped, the field still has focus and shows the end moment;
  - the same with typed text: the typed text stays.

  Screen (`wheel_playback_screen_test.dart`): mount `WheelScreen`, `WheelTransportRow` and a `Consumer` that passes `wheelLongitudes(computeWheelPositions(port, moment))` to `UnderPointerReadout`, with `FakePort()` (its longitudes move 1° per day).
  - `readoutText` differs after one playback interval (ZOD-WHL-009 criterion 2, playback half); the change is in the chips (the main reading follows the pointer, which playback never moves), so assert the Jupiter chip is there before and gone after;
  - with motion enabled and again with `MediaQuery(disableAnimations: true)`, starting with `play()` on the controller (no press or hover animation), after each of three intervals the moment has moved exactly one step and `tester.hasRunningAnimations` is false.

- [ ] **Step 2: Run** `"$FLUTTER" test test/time` in `packages/feature_wheel`. Expected: the row, fidelity and focused-field tests that need the button or D5 FAIL (no `Play` button; the focused field's text changes); the screen tests, the not-focused case, both typed-text cases and the focused-untouched range-edge case need only Task 1 and may already pass.
- [ ] **Step 3: Implement the row.** Replace the `SizedBox.square` slot with `ZodiannPlayButton`; add its `FocusNode`. Move the "leave the focused text field" code from `_step` into a method used by both. Press: `playing ? pause() : play()`. Generalise `_releaseFocus` to take the node and an enabled predicate on `WheelState`; play's is `s.playing || s.canStepBy(1)`. Update the class comment and the `_rest` comment (Tab goes on to Play, or past it when disabled; Shift+Tab to Back).
- [ ] **Step 4: Implement the field (D5).** `_syncText` returns without changing `_controller` or `_canonical` while the field has focus and the state is playing; `_onFocus` calls `_syncText()` after `_commit()`; the `listenManual` selects `(s.moment, s.playing)` instead of the moment alone, so the pause itself syncs (on the last tick the moment changes while still playing). Update the class comment.
- [ ] **Step 5: Run** `"$FLUTTER" test` in `packages/feature_wheel`. Expected: PASS.
- [ ] **Step 6: Lint, run** `"$DART" test test/architecture` from the root (PASS), **commit** `feat(ZOD-WHL-017): add play and pause to the transport row`.

### Task 4: Stop on leaving the wheel and on backgrounding

**Files:**
- Create: `apps/astro_mobile/lib/src/wheel/wheel_playback_guard.dart`
- Modify: `apps/astro_mobile/lib/src/app.dart`, `lib/src/navigation/active_route.dart` (doc comment: the wiring now exists)
- Test: `apps/astro_mobile/test/navigation/screen_switch_test.dart`

**Interfaces:**
- Consumes: `activeRouteProvider`, `AppRoute.wheel`, `wheelStateProvider`, `WheelController.pause`.
- Produces: `class WheelPlaybackGuard extends ConsumerStatefulWidget` with `const WheelPlaybackGuard({super.key, required this.child})`.

- [ ] **Step 1: Rewrite the playback tests on the real controller.** Delete `_Playback`, `_playbackProvider`, `_WithPlaybackStop` and the `withPlayback` flag; always pump `ZodiannApp`; override `wheelClockProvider` with a fixed instant. Observe `c.read(wheelStateProvider).moment` and `.playing`. Keep the four existing cases (drawer, `router.go`, warm deep link, refresh / same screen keeps playing). Every test that leaves playback running (the same-screen and open-drawer cases) calls `pause()` before it ends, in `try` / `finally`. Update the file's header comment. Add:
  - `hiding the app pauses`: send `resumed`, play, `inactive` (still playing), then `hidden` (paused); `paused`, then back `hidden`, `inactive`, `resumed`: still paused and the moment unchanged. Use `tester.binding.handleAppLifecycleStateChanged`.
  - `the open drawer is not a screen change`: open the drawer while playing and close it: still playing;
  - `switching screens does not create the wheel state`: go to settings, then about; `c.exists(wheelStateProvider)` is false.
- [ ] **Step 2: Run** `"$FLUTTER" test test/navigation/screen_switch_test.dart` in `apps/astro_mobile`. Expected: the leave and hide tests FAIL (still playing).
- [ ] **Step 3: Implement** the guard: `ref.listen(activeRouteProvider, …)` in `build`, an `AppLifecycleListener(onHide: …)` created in `initState` and disposed. Both call one method: `if (ref.exists(wheelStateProvider)) ref.read(wheelStateProvider.notifier).pause();` (so a screen switch never creates the wheel state, which would fix its "now" early). In `ZodiannApp.build`, return `WheelPlaybackGuard(child: MaterialApp.router(…))`, keeping `ref.watch(warmLinkProvider)` first.
- [ ] **Step 4: Run** `"$FLUTTER" test` in `apps/astro_mobile`. Expected: PASS (the drawer and warm-link tests included).
- [ ] **Step 5: Lint, commit** `feat(ZOD-WHL-017): pause playback on leaving the wheel`.

### Task 5: Review, verification and records

- [ ] **Step 1:** independent whole-branch review (`superpowers:requesting-code-review`); fix important findings test-first.
- [ ] **Step 2:** `superpowers:verification-before-completion`: `melos run lint`; `"$FLUTTER" test` in `shared_ui`, `feature_wheel`, `astro_mobile`, one at a time; `"$DART" test test/architecture`; `"$FLUTTER" build apk --debug` in `apps/astro_mobile` (build only: do not install).
- [ ] **Step 3:** record results. Tick this task's criteria (host). Tick ZOD-NAV-003 criterion 2 (its criterion 1 stays open for ZOD-DAT-007). Tick ZOD-WHL-009 criterion 2 and set it Done (the drag half closed in ZOD-WHL-010). Update `TASKS.md` and `docs/PROGRESS.md`. Add a ZOD-WHL-025 note: on a device, check that 110 ms playback keeps up (each tick computes eleven positions, aspects and the layout; not measured), that leaving the real wheel screen and backgrounding pause it, and the button's look. Add a ZOD-WHL-011 note (D4 covers the rotate drag only: decide how a change-date drag behaves while playing) and a ZOD-WHL-012 note (the same for keyboard and screen-reader date actions). In PROGRESS Technical Decisions, record `Pause` / `השהיה` as an exception to the kit-only copy rule (the kit has only `play`).
- [ ] **Step 4:** commit, push, open the PR, record its link (skill Section 8).

## Plan review

### Round 1: approve after corrections

| ID | Severity | Finding | Action |
|----|----------|---------|--------|
| C1 | Critical | Existing Tab-order tests fail once Play fills the slot | Applied differently: the test helper matches `ZodiannPlayButton`, because `ZodiannPressable` is not exported |
| I1 | Important | A focused date field stayed stale after playback stopped | Applied |
| I2 | Important | The edge-focus test could pass with the bug present | Applied (same helper adjustment as C1) |
| I3 | Important | No test resumed after a pause | Applied |
| I4 | Important | "The timer is not restarted" had no failing test | Applied |
| M1–M8 | Minor | No-easing with motion on; drawer test; start field tests from the controller; RED expectation; Jupiter chip assertion; `try`/`finally`; hand-off notes and copy record; focus-ring radius token | All applied |

Open items: none.

### Round 2 (focused on the round 1 corrections): approve

No Critical or Important finding. Four Minor wording corrections, all applied: single-press Tab assertions at the range edge; pausing in the app tests that leave playback running; the RED expectation; the focus-ring radius note.

Open items: none.

### Revision: the play and pause copy test

Round 1 (focused on the added test): approve. No Critical or Important finding; two Minor wording corrections (the test's place and name, the file header), both applied.

Open items: none.
