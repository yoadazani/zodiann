# ZOD-WHL-014 Time panel: date/time field and Now button: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The wheel has a displayed moment. A date-and-time field (typed, or chosen from a picker) and an accent-outline **Now** button set it; the device time-zone label states the real zone; the body positions for that moment come from `EphemerisPort`, are drawn by `BodyMarkersLayer`, and feed the "under the pointer" readout.

**Architecture:** `WheelState` gains `moment` (a UTC instant), the screen's one provider (ARCH-3) staying the only writer. Pure functions format and parse the field text in a zone. A derived provider turns the moment into positions through a port provider declared in `feature_wheel` (the app overrides it). `WheelScreen` feeds the markers to the canvas. `WheelTimeField` (field, picker, Now) and `WheelTimeZoneLabel` are separate widgets that this task builds and tests alone; ZOD-WHL-025 lays them out in the Time panel.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`EphemerisPort`, `Body`, `SupportedDateRange`), `gann_core` (`LocalTimeZone`, `DeviceTimeZone`, `localWallClock`), `shared_ui` (`ZodiannTextField`, `ZodiannButton`, `ZodiannIcons.calendar`, `ZodiannLocalizations`), `material_ui` (`showDatePicker`, `showTimePicker`), `flutter_timezone` (app only).

**Spec:** `assets/zodiann-specification.md` WH-11, NFR-A3, NFR-R2, L-7, L-12; `design-reference/zodiann/MASTER.md` §7.3 "Time panel"; `_source/wheel.html` lines 129-143 and `_source/kit.js` (`fmtField`, `localTz`); task file `docs/development/zodiac-wheel/ZOD-WHL-014-build-the-time-panel-date-time-field-and-now-button.md`.

## Decisions

Owner decisions (2026-12-06, this conversation) are D1, D2 and D5.

- **D1. The port provider lives in `feature_wheel` (owner).** `feature_wheel` declares `wheelEphemerisProvider` (`Provider<EphemerisPort>`, unbound: reading it throws a `StateError` naming `bootstrapOverrides`, like the app's `ephemerisPortProvider`). The app's `bootstrapOverrides` binds it to the same wrapped source it binds `ephemerisPortProvider` to, so the range guard (`SupportedRangeEphemeris`) is in front of it. This is the "first feature-side consumer decides" hand-off from the 2026-11-13 Technical Decision; record the outcome there. `ephemerisPortProvider` stays for app code.
- **D2. Zone label (owner).** `flutter_timezone` gives the IANA name, resolved once at startup in the app and bound to `deviceZoneNameProvider` (`Provider<String?>`, default `null`, declared in `feature_wheel`). The label is "Device time, `<name>` (UTC±h[:mm])" with the offset **at the shown moment** (DST aware, from `LocalTimeZone.offsetMinutesAt`); with no name it is "Device time (UTC±h[:mm])". Never a hard-coded value (criterion 3). A failed lookup binds `null`: the label degrades, the app does not fail.
- **D3. The moment in the one provider.** `WheelState` gains `moment` (`DateTime`, UTC, asserted `isUtc`); `WheelController.setMoment(DateTime utc)` and `setNow()`. No second provider. Equality and `hashCode` include it. The initial moment is the device's current UTC instant, read once from `wheelClockProvider` (`Provider<DateTime Function()>`, default `() => DateTime.now().toUtc()`, overridden in tests). ZOD-WHL-023 owns the screen-open state (including the Sun snap); this task only gives the state a time and a clock to read it from.
- **D4. Time and the pointer are independent.** `setMoment` leaves `pointerLongitude` and `dragMode` alone. Changing the time moves the bodies under a fixed pointer; it does not re-anchor the wheel.
- **D5. The field is typed text and a picker (owner).** `ZodiannTextField` with the calendar icon, `ltr: true` (L-7), submitted on Enter or focus loss. The calendar icon also opens `showDatePicker` and then `showTimePicker`. **There is no design reference for the picker dialogs**: they use the stock `material_ui` pickers under the app theme with 24-hour time, and the look is recorded as a design gap, not invented (MASTER). Date bounds are `SupportedDateRange` read as local calendar dates.
- **D6. Format.** English `dd/MM/yyyy  HH:mm` (two spaces, the kit's `fmtField`), Hebrew `d.M.yyyy  HH:mm` (L-12; the kit's `9.11.2026  12:00`), Western digits, 24-hour. The parser accepts one or more spaces and, for English, one- or two-digit day and month. **This is an interim format**: ZOD-L10-010 centralises date formatting and the English date-order setting; the format code sits in one file (`wheel_time_format.dart`) so that task replaces it, and a Technical Decision notes the hand-off. English always day-first here, as L-12's default.
- **D7. Local to UTC, with the DST rule (NFR-A3).** A typed or picked local wall-clock time becomes a UTC instant through `LocalTimeZone` (the project's one zone abstraction; `DeviceTimeZone` in production, a fake zone in tests, never the machine zone). A wall-clock time the zone skips (spring forward) is rejected as `nonexistent` with a message; a repeated one (autumn) takes the **first** occurrence. The field shows the zone's wall clock through `localWallClock`.
- **D8. Validation (NFR-R2).** `parseWheelMoment` returns a sealed result: `ParsedMoment(utc)`, `MalformedMoment`, `NonexistentLocalTime`, `OutsideSupportedRange` (judged on the **UTC instant** after conversion, `SupportedDateRange`, per its own doc). A failure shows a `danger` message under the field that says how to fix it (day/month/year ranges, a real calendar date such as 31/02 is malformed, the supported range 1900 to 2100, the skipped hour); the state keeps the **last valid** moment and the field keeps the user's text so it can be corrected. A valid new value updates the state at once and the field text is reformatted to the canonical form.
- **D9. Positions.** `wheelPositionsProvider` is a `Provider<Map<Body, EphemerisResult>>` computed from `moment` only (`ref.watch(wheelStateProvider.select((s) => s.moment))`) for every `Body` through `wheelEphemerisProvider`; a pointer drag does not recompute it. Derived: `wheelLongitudesProvider` (`Map<Body, double>` of the successes, the readout's input) and `wheelMarkersProvider` (`List<BodyMarker>`, `displayLongitude` = true longitude: the compact spread is ZOD-WHL-005/024). The visible-bodies setting is later; all bodies are shown.
- **D10. A body whose position failed is shown, not hidden.** `BodyMarkersLayer` draws only what it is given and the readout has no chip for a missing body, so `WheelScreen` also shows a one-line notice (`wheelPositionsUnavailable`: "No position for {bodies}") when any result is a failure. Visual treatment: the field's error-row style (16 px alert icon, 12 px `danger` text). **No design reference**: a design gap, recorded. With the range guard in front of the port, a failure is an out-of-range moment or a source error.
- **D11. The screen's layers.** `WheelScreen` passes `layers`: the three fixed layers as `const` instances (they have no `==`; a non-const instance repaints on every rebuild), then `BodyMarkersLayer(markers)`, then `PointerLayer` **last**. The layer list is rebuilt only when the markers change (the screen watches `wheelMarkersProvider`, whose value is equal while the moment is). `WheelCanvas`'s default layers stay as they are for other callers.
- **D12. Readout.** The readout is **not mounted** in the screen's layout here (ZOD-WHL-025 does, per its 2026-12-06 note). A test mounts `UnderPointerReadout(longitudes: ref.watch(wheelLongitudesProvider))` under the screen's provider and shows its text changing when the moment changes (criterion 2, readout half). The positions table is ZOD-WHL-018: criterion 2's table half is verified at the provider (`wheelPositionsProvider` changes), and the table's own test lands with WHL-018.
- **D13. Closing ZOD-WHL-010 criterion 1.** `wheel_drag_surface_test.dart` "only the pointer longitude changes" is extended to `moment`: a drag leaves `moment` equal to its pre-drag value. That ticks ZOD-WHL-010 criterion 1 and sets that task Done.
- **D14. Not in this task:** the step control (ZOD-WHL-015), back/forward (016), playback (017), the positions table (018), the change-date drag (011), the screen layout (025), the initial state (023), the date-order setting (L10-010), visible-bodies and node-type settings. `WheelTimeZoneLabel` is built here but placed at the end of the transport row by 016/017/025.

## Global Constraints

- Every command states its directory from the repository root; a `cd` does not carry between steps.
- All shell commands: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then call `"$D/flutter"` / `"$D/dart"`. Do not use `fvm.bat`. Run one package's tests at a time (low memory); after an interrupted run, run only what is left.
- Colours only from theme extensions; layout numbers only from `shared_ui/lib/src/theme/tokens/` (ARCH-7, guarded); text styles derive from `ZodiannTextStyles` roles. Copy only through the ARB files (EN and HE, `l10n:check`).
- Tests inject a fake `LocalTimeZone` (never the machine zone) and a fixed clock. Expected dates and strings are literals.
- One provider per screen (ARCH-3); one canvas (ARCH-5). No new dependency in `feature_wheel` except `gann_core` (already in the workspace through `shared_ui`); `flutter_timezone` only in `apps/astro_mobile`. Check the architecture guards (`test/architecture`) allow `feature_wheel` to import `gann_core`; if they do not, stop and surface it.
- Physical-device checks (zone label, picker) follow the project rules: the user's phone only, no emulator, never overwrite or remove the installed app without approval.

## Review Focus

1. The DST rule in both directions (skipped hour rejected, repeated hour first) and the range check on the UTC instant, with a zone at +14 and one at −10 (Task 1).
2. The state's one writer, and that a pointer drag neither recomputes positions nor changes `moment` (Tasks 2, 3, 4).
3. A failed or out-of-range position is visible, and the screen never draws a stale subset silently (Task 4).
4. The layer list: fixed layers `const`, the pointer last, one repaint per moment change (Task 4).
5. Hebrew: field and zone label lay out left to right as one unit, the format is Hebrew's, the wheel does not mirror (Tasks 1, 5).
6. The zone label is the device's, with the offset at the shown moment (Tasks 3, 5).

---

### Task 1: Field format, parse and zone label (pure)

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_time_format.dart`
- Test: `packages/feature_wheel/test/time/wheel_time_format_test.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export), `packages/feature_wheel/pubspec.yaml` (`gann_core`)

**Interfaces:**
- Produces: `String formatWheelMoment(DateTime utc, LocalTimeZone zone, {required bool hebrew})`; `sealed class ParsedMomentResult` with `ParsedMoment(DateTime utc)`, `MalformedMoment`, `NonexistentLocalTime`, `MomentOutsideSupportedRange`; `ParsedMomentResult parseWheelMoment(String text, LocalTimeZone zone, {required bool hebrew})`; `DateTime? utcFromLocalWallClock(int y, int mo, int d, int h, int mi, LocalTimeZone zone)` (null for a skipped time; first occurrence for a repeated one); `String formatUtcOffset(int minutes)` ("UTC+2", "UTC+5:30", "UTC-3").

- [ ] **Step 1: Write failing tests:** format of 2026-11-09 12:00 in a +2 zone is `09/11/2026  12:00` (EN) and `9.11.2026  12:00` (HE); parse round-trips both; parse accepts `9/11/2026 12:00` (EN, single space, one-digit day), rejects `31/02/2026 12:00`, `09/13/2026 12:00` (EN is day-first: month 13), `09/11/2026 24:00`, `09/11/2026`, empty, letters, and Hebrew-Indic digits as malformed; a fake Israel-2026 zone: `27/03/2026 02:30` is nonexistent, `25/10/2026 01:30` takes the first occurrence (+3); range: `01/01/1900 00:00` at +14 is outside, `31/12/2100 23:00` at −10 is outside, `31/12/2100 23:00` at +2 is inside, `01/01/1900 00:00` at +0 is inside; `formatUtcOffset` for 120, 330, −180, 0 and 345.
- [ ] **Step 2: Run** `"$D/flutter" test test/time/wheel_time_format_test.dart` in `packages/feature_wheel`. Expected: FAIL (undefined names).
- [ ] **Step 3: Implement.** Parse by a strict pattern, build the local time, convert with `utcFromLocalWallClock`, check `SupportedDateRange` on the UTC instant. No `DateTime.parse`.
- [ ] **Step 4: Run** the same test. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): add the time field's format and parser`.

### Task 2: The moment in the wheel state

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`
- Create: `packages/feature_wheel/lib/src/time/wheel_clock.dart` (`wheelClockProvider`, `deviceZoneNameProvider`, `wheelTimeZoneProvider` (`Provider<LocalTimeZone>`, default `DeviceTimeZone()`))
- Test: `packages/feature_wheel/test/state/wheel_state_test.dart`, `test/time/wheel_clock_test.dart`

**Interfaces:**
- Produces: `WheelState({pointerLongitude = 0, dragMode, required moment})`; `WheelController.setMoment(DateTime utc)`, `setNow()`; the providers above.

- [ ] **Step 1: Write failing tests:** the initial `moment` is the injected clock's value, read once; `setMoment` changes it and leaves pointer and mode alone; `setPointerLongitude` and `setDragMode` leave `moment` alone; a non-UTC argument throws `ArgumentError` and the state stays; the same moment does not notify; `setNow` reads the clock again; equal states are equal with equal hash codes; `deviceZoneNameProvider` defaults to null.
- [ ] **Step 2: Run** `"$D/flutter" test test/state test/time` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** Update every existing `WheelState(...)` call site in tests and the screen; keep the class doc's note.
- [ ] **Step 4: Run** the same command and the whole package suite. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): add the moment to the wheel state`.

### Task 3: Positions from the moment

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_positions.dart` (`wheelEphemerisProvider`, `wheelPositionsProvider`, `wheelLongitudesProvider`, `wheelMarkersProvider`)
- Modify: `apps/astro_mobile/lib/src/bootstrap.dart` or the file `bootstrapOverrides` lives in (bind `wheelEphemerisProvider`, `deviceZoneNameProvider`), `apps/astro_mobile/pubspec.yaml` (`flutter_timezone`), the app's startup (resolve the zone name once, `null` on failure)
- Test: `packages/feature_wheel/test/time/wheel_positions_test.dart`, `apps/astro_mobile/test/di/wheel_wiring_test.dart`

**Interfaces:**
- Consumes: Task 2 state; `EphemerisPort`.
- Produces: the four providers above.

- [ ] **Step 1: Write failing tests** (a fake `EphemerisPort` that records calls): positions cover all `Body.values`; `wheelLongitudesProvider` holds only successes; markers are in `Body` order with `displayLongitude == longitude`; a pointer change does **not** call the port again (call count unchanged); a moment change calls it once per body; the unbound port throws a `StateError` that names `bootstrapOverrides`; an `OutsideSupportedRange` result is absent from longitudes and present in positions. App test: `bootstrapOverrides` binds the wheel port to the same range-guarded source as `ephemerisPortProvider`, and the zone name provider is bound (a failing lookup binds null).
- [ ] **Step 2: Run** the feature test, then the app test (one package at a time). Expected: FAIL.
- [ ] **Step 3: Implement.** Check `flutter_timezone`'s current API (`getLocalTimezone()` returns a `TimezoneInfo` in 5.x) before wiring; add it with `pub add` in the app only.
- [ ] **Step 4: Run** both. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): compute the body positions for the moment`.

### Task 4: Markers on the screen, failure shown

**Files:**
- Modify: `packages/feature_wheel/lib/src/wheel_screen.dart`, `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated files), `packages/shared_ui/test/l10n/screen_copy_test.dart`
- Test: `packages/feature_wheel/test/wheel_screen_test.dart`, `test/wheel_drag_surface_test.dart`

**Interfaces:**
- Consumes: Tasks 2 and 3.
- Produces: the screen's layer list (D11) and the unavailable-positions notice (D10); key `wheelPositionsUnavailable`.

- [ ] **Step 1: Write failing tests:** the canvas's layers are the three const fixed layers, a `BodyMarkersLayer` with the provider's markers, and `PointerLayer` last; a moment change repaints once and a pointer drag does not rebuild the markers list (the same `BodyMarkersLayer` instance); a failing body shows the notice naming it and the rest are still drawn; with all bodies fine there is no notice; Hebrew and English copy; **extend** the "only the pointer longitude changes" test to `moment` (D13).
- [ ] **Step 2: Run** `"$D/flutter" test test/wheel_screen_test.dart test/wheel_drag_surface_test.dart` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** Add the two ARB keys with the `@` metadata the others have, run the l10n generation the repo uses.
- [ ] **Step 4: Run** the same tests, the whole package suite, and `shared_ui`'s l10n tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): draw the body markers on the wheel`.

### Task 5: The time field, picker, Now button and zone label

**Files:**
- Create: `packages/feature_wheel/lib/src/time/wheel_time_field.dart`, `lib/src/time/wheel_time_zone_label.dart`
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated), `packages/shared_ui/test/l10n/screen_copy_test.dart`, `packages/feature_wheel/lib/feature_wheel.dart`
- Test: `packages/feature_wheel/test/time/wheel_time_field_test.dart`, `test/time/wheel_time_zone_label_test.dart`, `test/time/wheel_time_field_fidelity_test.dart`; support `test/support/time_harness.dart`

**Interfaces:**
- Consumes: Tasks 1 to 3, `ZodiannTextField`, `ZodiannButton` (accent-outline), `ZodiannIcons.calendar`.
- Produces: `WheelTimeField` (a `ConsumerStatefulWidget`: the field, the picker action on its icon, the Now button; the field text follows the state when the state changes from elsewhere, unless the user is mid-edit) and `WheelTimeZoneLabel` (`ConsumerWidget`, text role `hint`/`label` as the kit's `.hint`, `text-3`).

New keys (kit copy, verbatim): `wheelTimeDateTime` "Date and time" / "תאריך ושעה", `wheelTimeNow` "Now" / "עכשיו", `wheelTimeZoneDevice` "Device time, {zone} ({offset})" / "שעון המכשיר, {zone} ({offset})", `wheelTimeZoneDeviceNoName` "Device time ({offset})" / "שעון המכשיר ({offset})", and the field's four error messages (D8) in both languages.

- [ ] **Step 1: Write failing tests:** (a) the field shows the state's moment in the fake zone, in the locale's format; (b) typing a valid value and submitting updates `moment` and reformats the text; so does losing focus; (c) each error kind shows its message, keeps the last valid moment, keeps the typed text, and is cleared by the next valid value; (d) a value outside 1900 to 2100 is rejected on the UTC instant; (e) **Now** sets the clock's instant and clears an error; (f) the picker opens from the calendar icon, a chosen date and time update the state, and cancelling changes nothing; the picker's bounds are the supported range; (g) a change from elsewhere (state set directly) updates the text; mid-edit text is not overwritten; (h) the zone label: with name `Asia/Jerusalem` and a +2 zone it reads "Device time, Asia/Jerusalem (UTC+2)"; at a summer moment in the fake DST zone it reads UTC+3; with a different fake zone it reads that zone's name and offset (not hard-coded); with no name it reads "Device time (UTC+2)"; (i) Hebrew: Hebrew copy and format, the field and the label are left to right as one unit, the button and label follow the ambient direction; (j) fidelity: the field row at the desktop width matches `01-zodiac-wheel_desktop_en_dark.png` "Time" panel (the date field 40 px high, the Now button accent outline), in the project's fidelity-test style (dark and light, EN and HE); (k) the field and button are reachable by keyboard and have semantic labels.
- [ ] **Step 2: Run** `"$D/flutter" test test/time` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement.** The field keeps its own `TextEditingController` and `FocusNode`; it validates on submit and on focus loss, never per keystroke. The picker: `showDatePicker` (first/last from `SupportedDateRange` as local dates, initial date from the current wall clock) then `showTimePicker` with `alwaysUse24HourFormat`; the pair's result goes through the same parse path as typed text. If the app's `MaterialApp` lacks the picker's localizations delegates for Hebrew, add them where the app sets its delegates (check first; surface it if the change is wider than a delegate).
- [ ] **Step 4: Run** the same tests, the whole package suite and `shared_ui`'s l10n tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-014): add the time field, Now button and zone label`.

### Task 6: Verification and records

- [ ] **Step 1: Readout and criterion 2.** A widget test mounts the screen's provider with `UnderPointerReadout(longitudes: ref.watch(wheelLongitudesProvider))` and a fake port whose positions depend on the moment; it shows the readout text changing when the field is submitted with a new value (D12).
- [ ] **Step 2: Whole-workspace checks** per package, one at a time, in the repo's usual order: `dart run melos run lint` (l10n check, icons, analyze, format), then each affected package's tests (`shared_ui`, `feature_wheel`, `astro_mobile`), including the architecture guards.
- [ ] **Step 3: Device check (if the phone is available; never overwrite the installed app without approval):** the field accepts a typed date, the picker opens and is usable in dark and light and in Hebrew, the zone label shows the real zone. If not run, say so in the records; it is not a ticked criterion.
- [ ] **Step 4: Records, after verification only:** the task file status and ticked criteria (criterion 1's screenshot match only if the fidelity test and the device check agree), the ZOD-WHL-010 task file criterion 1 and status, `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, Technical Decisions: the port-provider location, the zone-name source, the interim field format, the picker's design gap, the failure notice's design gap; verification evidence with the commands and the commit), and the hand-offs: ZOD-WHL-025 (place the field, the label at the end of the transport row, the readout, the notice), ZOD-WHL-018 (the positions table reads `wheelPositionsProvider`), ZOD-WHL-015/016/017 (call `setMoment`), ZOD-L10-010 (replace `wheel_time_format.dart`), ZOD-WHL-023 (initial state over `setNow`).
- [ ] **Step 5: Commit** `docs(ZOD-WHL-014): record the implementation and hand-offs`, then the independent whole-branch review, push and PR per the workflow.

## Risks and open items

- **Picker look (design gap):** no reference shows the pickers; they use the stock theme. If the owner wants a designed picker, that is a follow-up task.
- **Hebrew picker localizations:** may need the `GlobalMaterialLocalizations` delegates; checked in Task 5.
- **Notice for failed positions (design gap):** reuses the field error row style until a design exists.
- **`flutter_timezone` on the target platforms:** Android and iOS are supported by the package; iOS is not verifiable without a Mac (as for earlier tasks).
- **Interim date format:** replaced by ZOD-L10-010.
- **Subagents:** none; the tasks share `WheelState` and the screen, so they run sequentially in this session.
