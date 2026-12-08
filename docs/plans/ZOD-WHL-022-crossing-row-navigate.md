# ZOD-WHL-022 Tap a Crossing Row to Navigate Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (sequential, in the current session), with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tapping a degree-crossing row sets the time to that crossing, turns the wheel until the crossed degree is under the pointer, and scrolls the page up to the wheel (WH-19).

**Architecture:** `WheelCrossingResults` reports the tapped `Crossing`. `WheelCrossingsPanel` acts on it: it pauses, sets the moment through a new `WheelController.goToMoment`, calls `snapTo`, then scrolls the page to the widget holding a `GlobalKey` that the screen passes in. No new provider and no new dependency. Nothing mounts the panel on a screen yet (ZOD-WHL-025).

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `material_ui`, Riverpod, gen-l10n in `shared_ui`.

**Spec:** `assets/zodiann-specification.md` WH-19, WH-13, NFR-X6, L-8; `docs/development/zodiac-wheel/ZOD-WHL-022-implement-tap-crossing-row-to-navigate-interaction.md`; `design-reference/zodiann/MASTER.md` §10, §12.

**Branch:** `task/ZOD-WHL-022-crossing-row-navigate` (from `main` @ `ca7bb57`). **Dependencies:** ZOD-WHL-019 and 021 are Done and merged.

## Global Constraints

- Snap: `WheelController.snapTo(degree, animate:)`, 450 ms, `easeInOutCubic`, shortest arc.
- Reduced motion is `MediaQuery.disableAnimationsOf` **or** `MediaQuery.reduceMotionOf`: wheel and page both jump, with no animation frames.
- One screen-state provider in `feature_wheel` (ARCH-3; `test/architecture/wheel_single_provider_test.dart` unchanged).
- Strings come from `ZodiannLocalizations` in EN and HE (L-8). Keep each ARB file's line endings.
- Sizes come from tokens (`no_magic_dimensions_test.dart`), colours from theme extensions.
- No change to how a row is drawn at rest: the ZOD-WHL-021 layout tests stay as they are.
- Never read the machine's time zone in a test.
- Run the SDK as `"$HOME/fvm/versions/3.50.0/bin/flutter"` / `dart`, not through `fvm.bat`. One package at a time. Below, `flutter` and `dart` mean those paths.
- The repository is public: no device identifiers in any file or commit.

## Decisions

- **D1, the time set is the row's:** `crossingDisplayInstant(crossing)` (the crossing rounded to the nearest second), so the field and the row show the same minute. This is the task's "exact crossing moment"; it differs from `timeUtc` by at most 0.5 s.
- **D2, spoken name:** `crossingsShowOnWheel`, "Show on wheel" / "הצגה על הגלגל". The row's own date, body, sign and degree are read with it. Not in the kit, so not added to `screen_copy_test.dart`.
- **D3, a tap pauses playback** and it does not resume. Without this the next tick, 110 ms later, would move the time off the crossing (same as ZOD-WHL-019 D1).
- **D4, the date field always shows the crossing's moment.** A focused text field is left first, as the transport buttons do, so typed text is applied before the tap's time and never after it. Rejected typed text and its error are discarded, as **Now** does. This needs `WheelController.goToMoment`. Step buttons still keep rejected text (ZOD-WHL-016 D5).
- **D5, the page scroll** takes the snap's 450 ms and curve (MASTER §12 gives no page-scroll value) and jumps under reduced motion. It puts the wheel's top just below the top bar: the app shell draws content behind the bar, so `Scrollable.ensureVisible` alone would hide the top of the wheel. It runs after the next frame, so a height change caused by the tap is included.
- **D6, the screen names the wheel:** `WheelCrossingsPanel` takes a required `GlobalKey wheelKey`. With nothing mounted under the key, or no scroll view above it, the tap still sets time and wheel and does not scroll.
- **D7, list rows get the table rows' interaction look:** `surface-2` on hover, an inside `focus` ring for the keyboard, click cursor, Enter and Space. Not `ZodiannPressable`: its brightness filter and press offset are for buttons.

## Review Focus

1. Typed text in the date field, valid or rejected, when a row is tapped (touch or screen reader): the field ends on the crossing's time and stays there (Task 2).
2. A tap during playback: playback stops and the time stays on the crossing (Task 2).
3. A tap deep in the list and far down the page: the wheel arrives fully below the top bar; the inner list does not move (Task 3).
4. A second row tapped while the wheel is still turning: moment and pointer end at the second. A touch while the page is still scrolling stops the page and selects nothing, as Flutter does for any animated scroll (Task 3).
5. A drag that starts on a row, to scroll the list: it scrolls and selects nothing (Task 1).

---

### Task 1: Tappable crossing rows

**Files:**
- Modify: `packages/feature_wheel/lib/src/crossings/wheel_crossing_results.dart`, `wheel_crossings_panel.dart` (pass `onSelected: (_) {}`, replaced in Task 3), `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` and the generated files
- Test: `packages/feature_wheel/test/crossings/wheel_crossing_results_test.dart`, `packages/feature_wheel/test/support/crossings_harness.dart`

**Interfaces:**
- Produces: `WheelCrossingResults({Key? key, required List<Crossing> rows, required ValueChanged<Crossing> onSelected})`; `String ZodiannLocalizations.crossingsShowOnWheel`.

- [ ] **Step 1: Write the failing tests.** `pumpCrossingResults` gains `ValueChanged<Crossing>? onSelected` (default: does nothing). In both forms (widths 390 and 1440):
  - tapping the second of `[_sun(), _mercury, _node]` calls `onSelected` once with `_mercury`;
  - Tab reaches the first row; Enter calls it with `_sun()`, Space calls it again;
  - the row's merged node is `isSemantics(isButton: true, hasTapAction: true)`, and its label contains `Show on wheel` and still every part the existing "a row is read as one item" test lists;
  - Hebrew: the label contains `הצגה על הגלגל`;
  - with `_many(100)`, a vertical drag starting on a row scrolls and `onSelected` is not called.

  In the list form only: a mouse hover paints `ZodiannSurfaces.surface2` under that row and no other; keyboard focus draws a `focus` border inside the row's rect.
- [ ] **Step 2: Run** `cd packages/feature_wheel && flutter test test/crossings/wheel_crossing_results_test.dart`. Expected: FAIL, no `onSelected` parameter.
- [ ] **Step 3: Add the string** (`@crossingsShowOnWheel` description: the spoken action of a degree-crossings row; not in the kit; ZOD-WHL-022) and run `flutter gen-l10n` in `packages/shared_ui`.
- [ ] **Step 4: Implement.** Table rows pass `onTap` and `semanticLabel` to `ZodiannTableRow`. List rows are wrapped, inside the divider, in a private `_TappableRow({required VoidCallback onTap, required String semanticLabel, required Widget child})` that follows `ZodiannTableRow`'s own structure (`Semantics(container, button, label, onTap)` over `FocusableActionDetector` with `ActivateIntent`, `MouseRegion`, opaque `GestureDetector` excluded from semantics; fill under, ring over; `ZodiannStates.focusRingWidth`). The `MergeSemantics` per row stays. Update the class comment.
- [ ] **Step 5: Run** the same command, then `flutter test` in `packages/feature_wheel`, `flutter test test/l10n` in `packages/shared_ui` and `dart run melos run lint` at the root (pinned SDK's `bin` on `PATH`). Expected: PASS.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-022): make the crossing rows tappable`.

### Task 2: A time the field cannot hold against

**Files:**
- Create: `packages/feature_wheel/lib/src/time/leave_text_field.dart`
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`, `lib/src/time/wheel_time_field.dart`, `lib/src/time/wheel_transport_row.dart` (use the moved function)
- Test: `packages/feature_wheel/test/time/wheel_time_field_test.dart`

**Interfaces:**
- Produces:

```dart
// wheel_state.dart
/// How many times a moment was chosen that replaces whatever the date field
/// holds. Part of `==`, `hashCode` and `copyWith`; starts at 0.
final int momentResets;

/// Shows [utc] and counts a reset. Throws ArgumentError if [utc] is not UTC,
/// changing nothing.
void goToMoment(DateTime utc);

// leave_text_field.dart (not exported): the body of
// `_WheelTransportRowState._leaveTextField`, with its comment.
void leaveTextField();
```

- [ ] **Step 1: Write the failing tests** (`pumpTimePanel`; `target = DateTime.utc(2026, 11, 22, 5, 36)`, shown `22/11/2026 07:36`):
  - rejected text, field left (error shown), then `goToMoment(target)`: the text is `22/11/2026 07:36`, `errorText` is null;
  - focused field with typed, uncommitted text, then `goToMoment(target)`: the text is the target's; after leaving the field the moment is still `target`;
  - `goToMoment` with the moment already shown, over rejected text: the text and error are replaced too;
  - `goToMoment` with a local `DateTime` throws `ArgumentError`, state unchanged;
  - `setMoment(target)` over rejected text keeps the text and error (unchanged behaviour).
- [ ] **Step 2: Run** `cd packages/feature_wheel && flutter test test/time/wheel_time_field_test.dart`. Expected: FAIL, `goToMoment` undefined.
- [ ] **Step 3: Implement.** The field listens with `listenManual` to `momentResets` and then sets `_canonical`, the controller text and `_failure = null` (the three lines `_now` has today, moved into one method both use). Move `_leaveTextField` to `leaveTextField()` and call it from the transport row.
- [ ] **Step 4: Run** the same command, then `flutter test test/time test/state`. Expected: PASS, the existing transport and playback tests unchanged.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-022): let a chosen moment replace the date field's draft`.

### Task 3: The panel navigates and scrolls

**Files:**
- Modify: `packages/feature_wheel/lib/src/crossings/wheel_crossings_panel.dart`
- Create: `packages/feature_wheel/test/crossings/wheel_crossings_navigate_test.dart`
- Test support: `packages/feature_wheel/test/support/crossings_harness.dart`

**Interfaces:**
- Consumes: `WheelCrossingResults.onSelected`, `goToMoment`, `leaveTextField`, `pause`, `snapTo`, `crossingDisplayInstant`.
- Produces: `WheelCrossingsPanel({Key? key, required GlobalKey wheelKey})`.

**On a tap, in this order:** `leaveTextField()`; `pause()`; `goToMoment(crossingDisplayInstant(crossing))`; `snapTo(crossing.degree.toDouble(), animate: animate)`; then, in a post-frame callback (with `scheduleFrame()`), the scroll. `animate` and `MediaQuery.paddingOf(context).top` are read in `build`. The scroll:

```dart
if (!mounted) return;
final wheel = widget.wheelKey.currentContext;
if (wheel == null) return;
final position = Scrollable.maybeOf(wheel)?.position;
final box = wheel.findRenderObject();
if (position == null || box == null) return;
final target = (RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset - topInset)
    .clamp(position.minScrollExtent, position.maxScrollExtent);
// animateTo(snapDuration, easeInOutCubic), or jumpTo when not animating
```

- [ ] **Step 1: Harness.** `pumpCrossingsPanel` passes a fresh unattached `GlobalKey()`. Add `pumpCrossingsPage(tester, search, {Size window, bool reducedMotion, bool iosReduceMotion, bool withField})`: under `crossingsApp`, a `Scaffold(extendBodyBehindAppBar: true)` with a 64-high app bar whose body is a `SingleChildScrollView` padded at the top by the body's `MediaQuery` top padding, holding: a 300-high gap, a 500-high box carrying `wheelKey`, the `WheelTimeField` when `withField`, a 700-high gap, the panel, a 900-high gap. Returns `wheelKey`. The search answers 100 hand-built Sun and Mercury rows with distinct degrees and times. `crossingsApp` gains `disableAnimations` and `reduceMotion` (default false), applied in its builder's `copyWith`, as `table_harness.dart` does.
- [ ] **Step 2: Write the failing tests** (windows 390 × 844 and 1440 × 900 for the first). Timing: the page scroll starts in a post-frame callback, one frame after the snap's ticker. After a tap use `pump()`, `pump()`, then `pump(450 ms)` (or `pumpAndSettle`); for mid-way `pump()`, `pump()`, `pump(225 ms)`. Set starting offsets with `jumpTo`, then `pumpAndSettle` before the tap.
  - scroll the page so the panel is at the top, scroll the inner list deep, tap a visible row and let both animations end: moment is the row's `crossingDisplayInstant`; pointer equals its degree; the wheel box's top is at 64 (± 0.5) and the page offset is 300; the inner list's offset is unchanged (criteria 1 to 3);
  - mid-way (225 ms) the page offset is strictly between start and end;
  - while playing: `playing` is false afterwards and the moment is unchanged after 500 ms more;
  - `reducedMotion`, and separately `iosReduceMotion`: after two `pump()`s, pointer and page are final and `tester.binding.transientCallbackCount == 0`;
  - (`pumpCrossingsPanel`, where the page does not scroll) a second row tapped at 225 ms: moment and pointer end at the second;
  - (`pumpCrossingsPage`, 1440 × 900) `jumpTo` page offset 1800 and settle; tap the sixth row; `pump()`, `pump()`, `pump(225 ms)`; `tapAt` the centre of the first row, now on screen: the moment stays the sixth row's, the page offset is between 300 and 1800 and stays there, the wheel still ends on the sixth row's degree, no exception;
  - `withField`, rejected text in the field, tap a row: the field shows the row's time, no error;
  - `withField`, focused field with a valid typed time, row activated by the semantics tap action: the moment is the row's, stays after another pump, and no text field holds the focus;
  - focused From filter date with a new, unapplied date, row activated by the semantics tap action: the filter's From is the typed date and the moment is the tapped row's;
  - panel with an unattached key (`pumpCrossingsPanel`): tap sets moment and pointer, no exception;
  - a 2026-11-22 05:36:59.700Z crossing sets the moment to 05:37:00Z.
- [ ] **Step 3: Run** `cd packages/feature_wheel && flutter test test/crossings/wheel_crossings_navigate_test.dart`. Expected: FAIL, no `wheelKey` parameter.
- [ ] **Step 4: Implement,** and extend the panel's class comment: what a tap does; that `wheelKey` is created once and sits on a widget that stays mounted inside the page's scroll view; and that the panel's top `MediaQuery` padding is taken as the top bar's height.
- [ ] **Step 5: Run** the same command, then `flutter test` in `packages/feature_wheel`, `dart test test/architecture` at the root and `dart run melos run lint` (pinned SDK's `bin` on `PATH`). Expected: exit 0 each.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-022): go to a tapped crossing`.

### Task 4: Review, verification and records

- [ ] **Step 1:** Independent whole-branch review (superpowers:requesting-code-review) of `ca7bb57..HEAD`; fix important findings test-first.
- [ ] **Step 2:** Verify one at a time, recording exit codes, counts and the head: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture`; `dart run melos run lint` (pinned SDK's `bin` on `PATH`).
- [ ] **Step 3:** Task file: tick the three criteria on host evidence, saying no device run covers them. `docs/development/TASKS.md`, `docs/PROGRESS.md`. Note in ZOD-WHL-025: pass `WheelCrossingsPanel` a `wheelKey` on the wheel panel; use one non-lazy page scroll view (`SingleChildScrollView`, not `ListView`), or the wheel is unmounted when the user is far down and the page will not scroll; create `wheelKey` once, in the screen's `State`; do not remove the top `MediaQuery` padding between the shell and the panel; device check of the tap, the scroll under the top bar in both languages, reduced motion, and whether the positions table reads the crossed degree. Record D1 in this task's Notes; D1 to D3, and D2's string being outside the kit, under PROGRESS Technical Decisions. Note in ZOD-NFR-010: the crossing-row page scroll is a new animation to audit.
- [ ] **Step 4:** Commit, scan `git log -p origin/main..HEAD` for device identifiers and personal data, push, open the PR, record its link.

## Execution notes

Sequential, in the current session: Task 3 consumes Tasks 1 and 2. No subagent split is justified.

## Risks

- No device check until ZOD-WHL-025 mounts the screen; the scroll is proven against a harness shaped like the app shell, not the real layout.
- With a filter date typed but not applied, activating a row applies the date and recomputes the rows. A touch may then select nothing; a screen-reader tap still goes to the activated row, which can lie outside the new range.
- A touch during the 450 ms page scroll stops it where it is and selects nothing.
- At the set time the body can read one arcminute short of the crossed degree: the minute is rounded down, and the solver's moment is itself approximate (ZOD-CRS-002). Checked on a device with ZOD-WHL-025.
- Focus stays on the tapped row after the page moves; moving screen-reader focus to the wheel is not asked by WH-19.

## Plan review

**Round 1 (plan-reviewer, on `aad2ae8`): approve after corrections.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | a planned test tapped a row while the page was scrolling, which Flutter does not allow | applied: two tests, Review Focus 4, a risk |
| I1 | Important | the pump timings would fail a correct implementation | applied |
| I2 | Important | with the wheel at offset 0, "scroll to top" would pass every test | applied: a gap above the wheel |
| I3 | Important | no test failed without `leaveTextField()` | applied: a focus assertion and a filter-date test |
| M1 to M5 | Minor | mounted check; records; wheel key and top padding hand-off; arcminute risk; lint in Task 1 | all applied |

**Round 2 (focused, `aad2ae8..e9d92b5`): approve after corrections.** Every round 1 finding is resolved.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | the touch-during-scroll test had no window or start offset, so no row might be on screen | applied |
| M1 to M3 | Minor | reduced-motion flags in the harness; `PATH` for lint; settle setup scrolls | all applied |

Open items: none.
