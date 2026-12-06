# ZOD-WHL-014 Time panel: date/time field and Now button: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The wheel has a displayed moment. A date-and-time field (typed, or chosen from a picker) and an accent-outline **Now** button set it; the device time-zone label states the real zone; the body positions for that moment come from `EphemerisPort`, are drawn by `BodyMarkersLayer`, and feed the "under the pointer" readout.

**Architecture:** `WheelState` gains `moment` (a UTC instant), the screen's one state provider (ARCH-3) staying the only writer. Pure functions format and parse the field text in a zone, and turn a moment into positions, longitudes and markers. The only other providers are four named injection points (port, clock, zone name, zone), on a named allowlist in the ARCH-3 guard. `WheelScreen` computes the positions through a small cache keyed on the port and the moment, and feeds the markers to the canvas. `WheelTimeField` (field, picker, Now) and `WheelTimeZoneLabel` are separate widgets that this task builds and tests alone; ZOD-WHL-025 lays them out in the Time panel.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`EphemerisPort`, `Body`, `SupportedDateRange`), `gann_core` (`LocalTimeZone`, `DeviceTimeZone`, `localWallClock`), `shared_ui` (`ZodiannTextField` (extended, D5), `ZodiannButton`, `ZodiannIcons.calendar`, `ZodiannLocalizations`), `material_ui` (`showDatePicker`, `showTimePicker`), `flutter_timezone` (app only).

**Spec:** `assets/zodiann-specification.md` WH-11, NFR-A3, NFR-R2, L-7, L-12; `design-reference/zodiann/MASTER.md` §7.3 "Time panel"; `_source/wheel.html` lines 129-143 and `_source/kit.js` (`fmtField`, `localTz`); task file `docs/development/zodiac-wheel/ZOD-WHL-014-build-the-time-panel-date-time-field-and-now-button.md`.

## Decisions

Owner decisions (2026-12-06, this conversation) are D1, D2, D3 (the ARCH-3 allowlist), D5, D9 and D12.

- **D1. The port provider lives in `feature_wheel` (owner).** `feature_wheel` declares `wheelEphemerisProvider` (`Provider<EphemerisPort>`, unbound: reading it throws a `StateError` naming `bootstrapOverrides`, like the app's `ephemerisPortProvider`). The app's `bootstrapOverrides` binds it to the same wrapped source it binds `ephemerisPortProvider` to, so the range guard (`SupportedRangeEphemeris`) is in front of it: `ephemeris_wiring.dart` produces one wrapped instance and both providers take that value. This is the "first feature-side consumer decides" hand-off from the 2026-11-13 Technical Decision; record the outcome there. `ephemerisPortProvider` stays for app code. **Two guards change (Task 3):** `test/architecture/port_binding.dart` rule R2 flags any second `Provider<…EphemerisPort…>`, and rule R1 covers only `ephemerisPortProvider`. Both are extended: the one named feature declaration is exempt, and every binding of `wheelEphemerisProvider` must be the range-guarded instance, with negative controls (a second declaration, an unwrapped binding). Record the guard change in the Technical Decision.
- **D2. Zone label (owner).** `flutter_timezone` gives the IANA name, resolved once at startup in the app and bound to `deviceZoneNameProvider` (`Provider<String?>`, default `null`, declared in `feature_wheel`). The label is "Device time, `<name>` (UTC±h[:mm])" with the offset **at the shown moment** (DST aware, from `LocalTimeZone.offsetMinutesAt`); with no name it is "Device time (UTC±h[:mm])". Never a hard-coded value (criterion 3). A failed lookup binds `null`: the label degrades, the app does not fail. `formatUtcOffset` is locale-neutral; the label's text is laid out as one left-to-right unit in Hebrew (L-7).
- **D3. The moment in the one state provider; the ARCH-3 allowlist (owner).** `WheelState` gains `moment` (`DateTime`, UTC, asserted `isUtc`); `WheelController.setMoment(DateTime utc)` and `setNow()`. No second state provider. Equality and `hashCode` include it. The guard `test/architecture/wheel_single_provider_test.dart` allows exactly one provider declaration; it is amended with a **named allowlist** of the four injection providers (`wheelEphemerisProvider`, `wheelClockProvider`, `deviceZoneNameProvider`, `wheelTimeZoneProvider`), each with its reason, and a negative control (a fifth, unlisted provider fails). Derived values are not providers (D9). The initial moment is the device's current UTC instant, read once from `wheelClockProvider` (`Provider<DateTime Function()>`, default `() => DateTime.now().toUtc()`, overridden in tests). ZOD-WHL-023 owns the screen-open state (including the Sun snap); this task only gives the state a time and a clock to read it from.
- **D4. Time and the pointer are independent.** `setMoment` leaves `pointerLongitude` and `dragMode` alone. Changing the time moves the bodies under a fixed pointer; it does not re-anchor the wheel.
- **D5. The field is typed text and a picker (owner).** `ZodiannTextField` with the calendar icon, `ltr: true` (L-7), validated on Enter or focus loss. The calendar icon also opens `showDatePicker` and then `showTimePicker`. **`ZodiannTextField` gains an optional `onLeadingIconTap` and `leadingIconSemanticLabel` (owner)**, so the icon stays inside the input as in the kit. This reopens the ZOD-UI-005 component with a small, tested, backward-compatible change (default null: the icon stays `ExcludeSemantics` and untappable, as today); Task 5a does it, and the ZOD-UI-005 task file gets a note. **There is no design reference for the picker dialogs**: they use the stock `material_ui` pickers under the app theme with 24-hour time (the app's `MaterialApp` already carries `GlobalMaterialLocalizations`, so Hebrew needs no delegate), and the look is recorded as a design gap, not invented (MASTER). Date bounds are `SupportedDateRange` read as local calendar dates.
- **D6. Format.** English `dd/MM/yyyy  HH:mm` (two spaces, the kit's `fmtField`), Hebrew `d.M.yyyy  HH:mm` (the kit's `9.11.2026  12:00`; L-12), Western digits, 24-hour. The parser accepts one or more spaces and, for English, one- or two-digit day and month. **This is an interim format**: ZOD-L10-010 centralises date formatting and the English date-order setting; the format code sits in one file (`wheel_time_format.dart`) so that task replaces it, and a Technical Decision notes the hand-off. English is day-first here, matching the kit's `fmtField`; the default and the setting are decided by ZOD-L10-010.
- **D7. Local to UTC, with the DST rule (NFR-A3).** A typed or picked local wall-clock time becomes a UTC instant through `LocalTimeZone` (the project's one zone abstraction; `DeviceTimeZone` in production, a fake zone in tests, never the machine zone). A wall-clock time the zone skips (spring forward) is rejected as `nonexistent` with a message; a repeated one (autumn) takes the **first** occurrence. The field shows the zone's wall clock through `localWallClock`. **Algorithm** (`LocalTimeZone` has only `offsetMinutesAt(utc)`): for wall time `w` read as a UTC carrier, the candidates are `w − offsetMinutesAt(w − 24h)` and `w − offsetMinutesAt(w + 24h)`; keep a candidate `u` only if `u + offsetMinutesAt(u) == w`; none kept is nonexistent, two distinct kept take the earlier `u`, one kept is that one.
- **D8. Validation (NFR-R2).** `parseWheelMoment` returns a sealed result: `ParsedMoment(utc)`, `MalformedMoment`, `NonexistentLocalTime`, `MomentOutsideSupportedRange` (judged on the **UTC instant** after conversion, `SupportedDateRange`, per its own doc). A failure shows a `danger` message under the field that says how to fix it (day/month/year ranges, a real calendar date such as 31/02 is malformed, the supported range 1900 to 2100, the skipped hour); the state keeps the **last valid** moment and the field keeps the user's text so it can be corrected. A valid new value updates the state at once and the field text is reformatted to the canonical form.
- **D9. Positions, as functions (owner).** `computeWheelPositions(EphemerisPort port, DateTime utc)` returns `Map<Body, EphemerisResult>` for every `Body`; `wheelLongitudes(results)` returns the successes as `Map<Body, double>` (the readout's input); `wheelMarkers(longitudes)` returns `List<BodyMarker>` in `Body` order with `displayLongitude` = true longitude (the compact spread is ZOD-WHL-005/024). All pure, in `wheel_positions.dart`. `WheelPositionsCache` memoizes the last result on `(port identity, moment)`: `WheelScreen` becomes a `ConsumerStatefulWidget` holding one, so a pointer drag never recomputes. The screen owns the values; ZOD-WHL-025 passes them down to the readout and ZOD-WHL-018 to the table (hand-offs). The visible-bodies setting is later; all bodies are shown.
- **D10. A body whose position failed is shown, not hidden.** `BodyMarkersLayer` draws only what it is given and the readout has no chip for a missing body, so `WheelScreen` also shows a one-line notice (`wheelPositionsUnavailable`: "No position for {bodies}") when any result is a failure. Visual treatment: the field's error-row style (16 px alert icon, 12 px `danger` text). **No design reference**: a design gap, recorded. With the range guard in front of the port, a failure is an out-of-range moment or a source error.
- **D11. The screen's layers.** `WheelScreen` passes `layers`: the three fixed layers as `const` instances (they have no `==`; a non-const instance repaints on every rebuild), then `BodyMarkersLayer(markers)`, then `PointerLayer` **last**. The list is built from the cached markers; it compares equal (`listEquals`) across a pointer drag, and the port is called zero more times. (`WheelScreen` watches the whole state, so it still rebuilds on a drag, and the painter repaints on a drag as it does today.) `WheelCanvas`'s default layers stay as they are for other callers.
- **D12. Readout and criterion 2 (owner).** The readout is **not mounted** in the screen's layout here (ZOD-WHL-025 does, per its 2026-12-06 note). A test mounts `UnderPointerReadout` fed from the same functions and shows its text changing when the moment changes. The positions table is ZOD-WHL-018. Criterion 2 is **ticked with a scope note**: verified here are the wheel's markers, the computed positions and the readout test; the table half is covered by ZOD-WHL-018's own test, named in the task file.
- **D13. Closing ZOD-WHL-010 criterion 1.** `wheel_drag_surface_test.dart` "only the pointer longitude changes" is extended to `moment`: a drag leaves `moment` equal to its pre-drag value. That ticks ZOD-WHL-010 criterion 1 and sets that task Done.
- **D14. Not in this task:** the step control (ZOD-WHL-015), back/forward (016), playback (017), the positions table (018), the change-date drag (011), the screen layout (025), the initial state (023), the date-order setting (L10-010), visible-bodies and node-type settings. `WheelTimeZoneLabel` is built here but placed at the end of the transport row by 016/017/025.

## Global Constraints

- Every command states its directory from the repository root; a `cd` does not carry between steps.
- All shell commands: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then call `"$D/flutter"` / `"$D/dart"`. Do not use `fvm.bat`. Run one package's tests at a time (low memory); after an interrupted run, run only what is left.
- Colours only from theme extensions; layout numbers only from `shared_ui/lib/src/theme/tokens/` (ARCH-7, guarded); text styles derive from `ZodiannTextStyles` roles. Copy only through the ARB files (EN and HE, `l10n:check`).
- Tests inject a fake `LocalTimeZone` (never the machine zone) and a fixed clock. Expected dates and strings are literals.
- One state provider per screen (ARCH-3), plus the four allowlisted injection providers (D3); one canvas (ARCH-5). After Tasks 2, 3 and 5, run the architecture guards from the repository root: `"$D/dart" test test/architecture/wheel_single_provider_test.dart`, then `port_binding_test.dart`, `no_text_literals_test.dart` and the dependency guards (`dependency_closure`, `no_network`, the Gate-1 allowlists), one at a time.
- No new dependency in `feature_wheel` except `gann_core` (already in the workspace through `shared_ui`); `flutter_timezone` only in `apps/astro_mobile`. If a guard does not allow either, stop and surface it.
- Physical-device checks (zone label, picker) follow the project rules: the user's phone only, no emulator, never overwrite or remove the installed app without approval.

## Review Focus

1. The DST rule in both directions at both edges of each transition, and the range check on the UTC instant, with a zone at +14 and one at −10 (Task 1).
2. The state's one writer, the guard allowlist, and that a pointer drag neither recomputes positions nor changes `moment` (Tasks 2, 3, 4).
3. A failed or out-of-range position is visible, and the screen never draws a stale subset silently (Task 4).
4. The layer list: fixed layers `const`, the pointer last, equal across a drag (Task 4).
5. Hebrew: field and zone label lay out left to right as one unit, the format is Hebrew's, the wheel does not mirror (Tasks 1, 5).
6. The zone label is the device's, with the offset at the shown moment (Tasks 3, 5).
7. The `ZodiannTextField` change is backward compatible and its guards (no text literals, semantics) hold (Task 5a).

---

### Task 1: Field format, parse and zone label (pure)

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_time_format.dart`
- Create: `packages/feature_wheel/test/support/fake_zone.dart` (a rule-based `LocalTimeZone` with transitions, mirroring Israel 2026: spring forward 27 March 02:00 to 03:00, fall back 25 October 02:00 to 01:00; never the machine zone)
- Test: `packages/feature_wheel/test/time/wheel_time_format_test.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export), `packages/feature_wheel/pubspec.yaml` (`gann_core`)

**Interfaces:**
- Produces: `String formatWheelMoment(DateTime utc, LocalTimeZone zone, {required bool hebrew})`; `sealed class ParsedMomentResult` with `ParsedMoment(DateTime utc)`, `MalformedMoment`, `NonexistentLocalTime`, `MomentOutsideSupportedRange`; `ParsedMomentResult parseWheelMoment(String text, LocalTimeZone zone, {required bool hebrew})`; `DateTime? utcFromLocalWallClock(int y, int mo, int d, int h, int mi, LocalTimeZone zone)` (the D7 algorithm); `String formatUtcOffset(int minutes)` (locale-neutral).

- [ ] **Step 1: Write failing tests:** format of 2026-11-09 12:00 in a +2 zone is `09/11/2026  12:00` (EN) and `9.11.2026  12:00` (HE); parse round-trips both; parse accepts `9/11/2026 12:00` (EN, single space, one-digit day), rejects `31/02/2026 12:00`, `09/13/2026 12:00` (EN is day-first: month 13), `09/11/2026 24:00`, `09/11/2026`, empty, letters, and Hebrew-Indic digits as malformed; with the fake Israel-2026 zone: `27/03/2026 02:30` is nonexistent, `25/10/2026 01:30` takes the first occurrence (+3), and `utcFromLocalWallClock` at both edges of each transition (01:59, 02:00, 02:59, 03:00 on 27 March; 00:59, 01:00, 01:59, 02:00 on 25 October) gives literal results; range: `01/01/1900 00:00` at +14 is outside, `31/12/2100 23:00` at −10 is outside, `31/12/2100 23:00` at +2 is inside, `01/01/1900 00:00` at +0 is inside; `formatUtcOffset` for 120 → "UTC+2", 330 → "UTC+5:30", 345 → "UTC+5:45", −180 → "UTC-3", −210 → "UTC-3:30", 0 → "UTC+0".
- [ ] **Step 2: Run** `"$D/flutter" test test/time/wheel_time_format_test.dart` in `packages/feature_wheel`. Expected: FAIL (undefined names).
- [ ] **Step 3: Implement.** Parse by a strict pattern, build the local time, convert with `utcFromLocalWallClock`, check `SupportedDateRange` on the UTC instant. No `DateTime.parse`.
- [ ] **Step 4: Run** the same test. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): add the time field's format and parser`.

### Task 2: The moment in the wheel state

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`, `test/architecture/wheel_single_provider.dart` and `wheel_single_provider_test.dart` (the D3 allowlist and its negative control)
- Create: `packages/feature_wheel/lib/src/time/wheel_clock.dart` (`wheelClockProvider`, `deviceZoneNameProvider`, `wheelTimeZoneProvider` (`Provider<LocalTimeZone>`, default `DeviceTimeZone()`))
- Test: `packages/feature_wheel/test/state/wheel_state_test.dart`, `test/time/wheel_clock_test.dart`

**Interfaces:**
- Produces: `WheelState({pointerLongitude = 0, dragMode, required moment})`; `WheelController.setMoment(DateTime utc)`, `setNow()`; the providers above.

- [ ] **Step 1: Write failing tests:** the initial `moment` is the injected clock's value, read once; `setMoment` changes it and leaves pointer and mode alone; `setPointerLongitude` and `setDragMode` leave `moment` alone; a non-UTC argument throws `ArgumentError` and the state stays; the same moment does not notify; `setNow` reads the clock again; equal states are equal with equal hash codes; `deviceZoneNameProvider` defaults to null. Guard: the allowlisted providers pass and a fifth, unlisted one fails.
- [ ] **Step 2: Run** `"$D/flutter" test test/state test/time` in `packages/feature_wheel`, and the guard test from the repository root. Expected: FAIL.
- [ ] **Step 3: Implement.** `WheelController.build` reads `wheelClockProvider` once, so only the `WheelState(...)` call sites in tests need the new argument. Update them; keep the class doc's note and correct it ("derived values are pure functions of the state and the injected providers").
- [ ] **Step 4: Run** the same commands and the whole package suite. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): add the moment to the wheel state`.

### Task 3: Positions from the moment

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_positions.dart` (`wheelEphemerisProvider`; `computeWheelPositions`, `wheelLongitudes`, `wheelMarkers`, `WheelPositionsCache` of D9)
- Modify: `apps/astro_mobile/lib/src/bootstrap.dart` and `lib/src/di/ephemeris_wiring.dart` (bind `wheelEphemerisProvider` to the same wrapped instance as `ephemerisPortProvider`; bind `deviceZoneNameProvider`), `apps/astro_mobile/pubspec.yaml` (`flutter_timezone`), the app's startup (resolve the zone name once, `null` on failure), `test/architecture/port_binding.dart` and `port_binding_test.dart` (D1)
- Test: `packages/feature_wheel/test/time/wheel_positions_test.dart`, `apps/astro_mobile/test/di/wheel_wiring_test.dart`

**Interfaces:**
- Consumes: Task 2 state; `EphemerisPort`.
- Produces: the port provider, `computeWheelPositions`, `wheelLongitudes`, `wheelMarkers`, `WheelPositionsCache`.

- [ ] **Step 1: Write failing tests** (a fake `EphemerisPort` that records calls): positions cover all `Body.values`; `wheelLongitudes` holds only successes; markers are in `Body` order with `displayLongitude == longitude`; the cache returns the same object for the same `(port, moment)` and calls the port zero more times, and recomputes once per body for a new moment or port; the unbound port provider throws a `StateError` that names `bootstrapOverrides`; an `OutsideSupportedRange` result is absent from longitudes and present in positions. App test: `bootstrapOverrides` binds the wheel port to the same range-guarded source as `ephemerisPortProvider`, and the zone name provider is bound (a failing lookup binds null). Guard tests: the amended `port_binding` allows only the one feature declaration and fails a second declaration and an unwrapped binding (negative controls).
- [ ] **Step 2: Run** the feature test, the app test, then the guards from the repository root (one at a time). Expected: FAIL.
- [ ] **Step 3: Implement.** Check `flutter_timezone`'s current API (verify, do not assume: 5.x returns a `TimezoneInfo` from `getLocalTimezone()`) and its Android build needs before wiring; add it with `pub add` in the app only. Make `ephemeris_wiring.dart` produce one wrapped instance used by both bindings, without tripping rule R3. The R2 exemption is keyed on the file `packages/feature_wheel/lib/src/time/wheel_positions.dart` and the name `wheelEphemerisProvider`, never loosened globally; the "second declaration" negative control is a second `Provider<EphemerisPort>` in that same file and one elsewhere.
- [ ] **Step 4: Run** the same commands and the guards that cover dependencies. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): compute the body positions for the moment`.

### Task 4: Markers on the screen, failure shown

**Files:**
- Modify: `packages/feature_wheel/lib/src/wheel_screen.dart` (a `ConsumerStatefulWidget` holding the cache), `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated files), `packages/shared_ui/test/l10n/screen_copy_test.dart`
- Test: `packages/feature_wheel/test/wheel_screen_test.dart`, `test/wheel_drag_surface_test.dart`

**Interfaces:**
- Consumes: Tasks 2 and 3 (the cache and functions).
- Produces: the screen's layer list (D11) and the unavailable-positions notice (D10); key `wheelPositionsUnavailable`.

- [ ] **Step 1: Write failing tests:** the canvas's layers are the three const fixed layers, a `BodyMarkersLayer` with the cached markers, and `PointerLayer` last; a moment change gives a new markers list; across a pointer drag the layer list compares equal (`listEquals`) and the port is called zero more times; a failing body shows the notice naming it and the rest are still drawn; with all bodies fine there is no notice; Hebrew and English copy; **extend** the "only the pointer longitude changes" test to `moment` (D13).
- [ ] **Step 2: Run** `"$D/flutter" test test/wheel_screen_test.dart test/wheel_drag_surface_test.dart` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** Add the ARB key with the `@` metadata the others have, run the l10n generation the repo uses.
- [ ] **Step 4: Run** the same tests, the whole package suite, and `shared_ui`'s l10n tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): draw the body markers on the wheel`.

### Task 5a: A tappable leading icon on `ZodiannTextField`

**Files:**
- Modify: `packages/shared_ui/lib/src/widgets/zodiann_text_field.dart`, `docs/development/shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md` (a note)
- Test: the field's existing test file in `packages/shared_ui/test` (find it; extend it)

**Interfaces:**
- Produces: optional `onLeadingIconTap` (`VoidCallback?`) and `leadingIconSemanticLabel` (`String?`). Both null: today's behaviour exactly. With a handler the icon is a button with the label (the label is required when the handler is set: assert), a hit area the field's full height (40 px: the box must not grow) by at least `ZodiannDimensions.minTouchTarget` wide (the 4 px shortfall against a 44 px square is a recorded design note; a 44 px height would be a design change), keyboard-focusable and activatable, and inert when the field is disabled.

- [ ] **Step 1: Write failing tests:** tapping the icon calls the handler and neither focuses the field nor changes the text; the label and button role are exposed; with no handler the icon stays excluded from semantics and the existing tests pass unchanged; a disabled field ignores the tap; the handler without a label asserts; the hit area is exactly the box height by at least `minTouchTarget` wide, and the field box is still 40 px tall with the handler set; Hebrew placement unchanged.
- [ ] **Step 2: Run** the field's test file in `packages/shared_ui`. Expected: FAIL.
- [ ] **Step 3: Implement** the smallest change; no new token unless the target size has none (then add it to the token file, ARCH-7).
- [ ] **Step 4: Run** the same file, the whole `shared_ui` suite, and `no_text_literals_test.dart` from the repository root. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): make the text field's leading icon tappable`.

### Task 5: The time field, picker, Now button and zone label

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_time_field.dart`, `lib/src/time/wheel_time_zone_label.dart`
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated), `packages/shared_ui/test/l10n/screen_copy_test.dart`, `packages/feature_wheel/lib/feature_wheel.dart`
- Test: `packages/feature_wheel/test/time/wheel_time_field_test.dart`, `test/time/wheel_time_zone_label_test.dart`, `test/time/wheel_time_field_fidelity_test.dart`; support `test/support/time_harness.dart` (uses Task 1's `fake_zone.dart`)

**Interfaces:**
- Consumes: Tasks 1 to 3 and 5a, `ZodiannButton` (accent-outline), `ZodiannIcons.calendar`.
- Produces: `WheelTimeField` (a `ConsumerStatefulWidget`: the field, the picker on its icon, the Now button; the field text follows the state when the state changes from elsewhere, unless the user is mid-edit) and `WheelTimeZoneLabel` (`ConsumerWidget`, the `hint` look: `text-3`, as the kit's `.hint`).

New keys (kit copy, verbatim): `wheelTimeDateTime` "Date and time" / "תאריך ושעה", `wheelTimeNow` "Now" / "עכשיו", `wheelTimeZoneDevice` "Device time, {zone} ({offset})" / "שעון המכשיר, {zone} ({offset})", `wheelTimeZoneDeviceNoName` "Device time ({offset})" / "שעון המכשיר ({offset})", `wheelTimeOpenPicker` (the icon's semantic label), and the field's four error messages (D8), in both languages.

- [ ] **Step 1: Write failing tests:** (a) the field shows the state's moment in the fake zone, in the locale's format; (b) typing a valid value and submitting updates `moment` and reformats the text; so does losing focus (a `FocusNode` listener); (c) each error kind shows its message, keeps the last valid moment, keeps the typed text, and is cleared by the next valid value; (d) a value outside 1900 to 2100 is rejected on the UTC instant; (e) **Now** sets the clock's instant and clears an error; **tapping Now while the field has focus applies Now exactly once** (no stale re-validation of the old text); (f) the picker opens from the calendar icon, a chosen date and time update the state, cancelling at either step changes nothing, and the picker's bounds are the supported range; (g) a change from elsewhere (state set directly) updates the text; mid-edit text is not overwritten; (h) the zone label: with name `Asia/Jerusalem` and a +2 zone it reads "Device time, Asia/Jerusalem (UTC+2)"; at a summer moment in the fake DST zone it reads UTC+3; with a different fake zone it reads that zone's name and offset (not hard-coded); with no name it reads "Device time (UTC+2)"; (i) Hebrew: Hebrew copy and format; the field and the label's text are one left-to-right unit (the label reads `שעון המכשיר, Asia/Jerusalem (UTC+2)` with the Latin run isolated); the button follows the ambient direction; (j) fidelity: the field row at the desktop width against `01-zodiac-wheel_desktop_en_dark.png` "Time" panel (the 40 px field with its icon inside, the Now button in accent outline), in the style of `test/wheel_drag_mode_bar_fidelity_test.dart` and `test/support/wheel_capture.dart`, dark and light, EN and HE; (k) the field, icon and button are reachable by keyboard and have semantic labels.
- [ ] **Step 2: Run** `"$D/flutter" test test/time` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** The field keeps its own `TextEditingController` and `FocusNode`; it validates on submit and when `hasFocus` goes false, never per keystroke. The picker: `showDatePicker` (first/last from `SupportedDateRange` as local dates, initial date from the current wall clock) then `showTimePicker` with 24-hour time; the pair's result goes through the same parse path as typed text.
- [ ] **Step 4: Run** the same tests, the whole package suite, `shared_ui`'s l10n tests, and the guards (`no_text_literals_test.dart`, the l10n check). Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): add the time field, Now button and zone label`.

### Task 6: Verification and records

- [ ] **Step 1: Readout and criterion 2.** A widget test mounts the screen's provider with an `UnderPointerReadout` fed by the D9 functions and a fake port whose positions depend on the moment; it shows the readout text changing when the field is submitted with a new value (D12).
- [ ] **Step 2: Whole-workspace checks,** one package at a time, with the pinned SDK by path: `"$D/dart" run melos run lint` (l10n check, icons, analyze, format), then each affected package's tests (`shared_ui`, `feature_wheel`, `astro_mobile`) and the architecture guards.
- [ ] **Step 3: Device check (if the phone is available; never overwrite the installed app without approval):** the field accepts a typed date, the picker opens and is usable in dark and light and in Hebrew, the zone label shows the real zone. If not run, say so in the records; it is not a ticked criterion.
- [ ] **Step 4: Records, after verification only:** the task file status and criteria (criterion 2 with its scope note, D12; criterion 1's screenshot match only if the fidelity test and the device check agree), the ZOD-WHL-010 task file criterion 1 and status, the ZOD-UI-005 note, `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, Technical Decisions: the port-provider location and the two guard changes, the ARCH-3 allowlist, the zone-name source, the interim field format, the tappable icon, the picker's and the notice's design gaps; verification evidence with the commands and the commit), and the hand-offs: ZOD-WHL-025 (place the field, the label at the end of the transport row, the readout and the notice; pass the screen's positions down), ZOD-WHL-018 (the table reads the screen's positions; its test closes criterion 2's table half), ZOD-WHL-015/016/017 (call `setMoment`), ZOD-L10-010 (replace `wheel_time_format.dart`), ZOD-WHL-023 (initial state over `setNow`).
- [ ] **Step 5: Commit** `docs(ZOD-WHL-014): record the implementation and hand-offs`, then the independent whole-branch review, push and PR per the workflow.

## Risks and open items

- **Picker look (design gap):** no reference shows the pickers; they use the stock theme. A designed picker would be a follow-up.
- **Notice for failed positions (design gap):** reuses the field error row style until a design exists.
- **`flutter_timezone` on the target platforms:** Android and iOS are supported by the package; iOS is not verifiable without a Mac (as for earlier tasks).
- **Interim date format:** replaced by ZOD-L10-010.
- **Subagents:** none; the tasks share `WheelState` and the screen, so they run sequentially in this session.

## Plan review

### Round 1 (independent, `plan-reviewer`)

Verdict: needs user decision (three owner decisions, since answered). No claim was run; every finding is from reading code.

| ID | Severity | Finding | Done |
|----|----------|---------|------|
| C1 | Critical | Seven new providers against the ARCH-3 guard's count of one | Owner chose pure functions plus a named allowlist of four injection providers: D3, D9, Tasks 2 to 4. Applied |
| C2 | Critical | `port_binding` rule R2 rejects a second `EphemerisPort` provider; rule R1 does not cover the new binding | D1 and Task 3: both rules extended with negative controls. Applied |
| C3 | Critical | The leading icon of `ZodiannTextField` has no tap handler | Owner chose to extend the component: D5 and the new Task 5a. Applied |
| I1 | Important | No algorithm for local-to-UTC | D7 algorithm and Task 1 edge-case tests. Applied |
| I2 | Important | No DST fake zone | `test/support/fake_zone.dart` in Task 1. Applied |
| I3 | Important | "Same layer instance" assertion is wrong | D11 and Task 4 reworded to `listEquals` and zero extra port calls. Applied |
| I4 | Important | No focus-loss callback; Now-versus-blur race | `FocusNode` listener and a Now-once test in Task 5. Applied |
| I5 | Important | Criterion 2 only partly evidenced | Owner chose to tick it with a scope note: D12, Task 6. Applied |
| I6 | Important | Hebrew isolation of "UTC+2" | D2 and test (i). Applied |
| I7 | Important | English date order stated as a default | D6 reworded. Applied |
| M1 | Minor | Offset format cases | Task 1 literals. Applied |
| M2 | Minor | Fidelity helper unnamed | Test (j) names it. Applied |
| M3 | Minor | The bootstrap files unnamed | Task 3 names them. Applied |
| M4 | Minor | Dependency guards for `flutter_timezone` | Global Constraints and Task 3. Applied |
| M5 | Minor | SDK-by-path form of the lint command | Task 6 step 2. Applied |

Open items: none from round 1. Round 2 follows on the revision.

### Round 2 (focused, `plan-reviewer`, on `3e8f7b9..2882c54`)

Verdict: approve. Round 1's findings C1 to C3 and I1 to I7 and M1 to M5 are resolved; no stale wording remains. No claim was run; the D7 algorithm was hand-traced for the Israel 2026 zone and the range literals were checked.

| ID | Severity | Finding | Done |
|----|----------|---------|------|
| I1 | Important | Task 5a: a 44 px target cannot fit a 40 px field | Hit area is the box height by at least `minTouchTarget` wide; the field stays 40 px and a test asserts it; the shortfall is a design note. Applied |
| M1 | Minor | The ZOD-UI-005 path | Named. Applied |
| M2 | Minor | The R2 exemption must be keyed, not global | Task 3 step 3 says so; negative control specified. Applied |
| M3 | Minor | `moment` is required: only test call sites change | Task 2 step 3. Applied |
| M4 | Minor | Offset literals use a hyphen | Kept; the ARB `{offset}` tests use the same literal. No change |

Open items: none. The two design gaps (the picker's look, the notice's look) are recorded in Risks and open items.
