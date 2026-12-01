# ZOD-EPH-006 One Time Conversion for Both Position Sources: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans and implement task by task, in order, in one session. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The astronomy-engine backup turns a UTC instant into time the same way the Swiss Ephemeris adapter does, so switching sources changes no time handling.

**Architecture:** `AstronomyEphemeris` dispatches on the existing `ephemerisTimeFor`: before 1972 it calls the shim's UT entry (unchanged), from 1972 a new TT entry. The shim solves for the library UT whose own delta T lands on that TT, then sets TT exactly, so the library's light-time back-dating stays consistent with no global state.

**Tech Stack:** Dart 3.14.0 / Flutter 3.50.0 (pinned, FVM), C (the project-authored astronomy shim), `ffigen` (libclang at `C:\Program Files\LLVM`), gcc 5.1 for host tools. No new dependency.

**Spec:** design [`docs/superpowers/specs/2026-12-01-zod-eph-006-backup-time-scale-design.md`](../superpowers/specs/2026-12-01-zod-eph-006-backup-time-scale-design.md); [time-conversion record](../decisions/ZOD-EPH-002-time-scale.md). **Task file:** [`ZOD-EPH-006`](../development/computation-engine/ZOD-EPH-006-align-the-backup-source-time-scale-conversion-with-the-primary.md). **Branch:** `task/ZOD-EPH-006-align-backup-time-scale` (from `main` @ `2ed8ad7`). Dependencies ZOD-EPH-002 and ZOD-EPH-004 are merged.

## Global Constraints

- One leap-second table: the Dart `LeapSecondTable`. No copy in C.
- No global delta T state in the native library; the project's native sources never call `Astronomy_SetDeltaTFunction` or `Astronomy_TerrestrialTime`.
- Nothing under `native/astronomy_c/upstream/` or `native/swisseph/` changes.
- Unchanged: the primary adapter and `packages/ephemeris_swiss`, `EphemerisPort`, the backup's covered range (1899-12-31T12:00Z to 2100-01-01T12:00Z), the specification.
- Before 1972 the backup's computation is numerically unchanged.
- No frozen tolerance, bound or expected value is changed. The ACC-2 bound is 60″. If a device bound is exceeded, stop and ask.
- No new request to JPL Horizons.
- No lock around the backup library (open item, outside this task).
- Host tests never need a C toolchain and never call a native binding.
- In Git Bash, first `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"`. One test process at a time. If `git status --short` shows the generated files in `packages/shared_ui/lib/l10n/` deleted, restore them with `git checkout -- packages/shared_ui/lib/l10n`.
- Android tools are not on `PATH`; for Tasks 6 and 8 also: `export PATH="$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/build-tools/36.0.0:$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/platform-tools:$PATH"`.
- Before every commit: `dart run melos run lint` from the root exits 0.
- Commits: `<type>(ZOD-EPH-006): …` with the session's attribution trailers; explicit staging only.
- Device: a physical Android phone only, application id `com.zodiann.app.devicetest`; documents write `-d <device id>`.

## Review Focus

1. An instant whose TT has no matching library UT (the 9.9 ms delta T jump of January 1986) must still be computed at exactly that TT. Pinned in Tasks 1 and 6.
2. 1972-01-01T00:00:00Z and one microsecond before it must take different paths, as in the primary. Pinned in Task 2.
3. A caller's own leap table must reach both sources. Pinned in Task 2.
4. The two ends of the backup's range, one on each path, still succeed, and the node is untouched. Pinned in Tasks 2 and 6.
5. A non-finite TT, an invalid body id or `Body.node` at the new entry fails loudly and writes nothing. Pinned in Tasks 1 and 6.

## Decisions

- **Mechanism:** design section 4, approach S, with TT set exactly. Three solving steps.
- **`BodyStateSource.bodyState` keeps its name and meaning (the UT call);** the TT call is `bodyStateTt`. The retarded-velocity and Moon-derivative device tests keep using `bodyState`.
- **TT value:** `daysSinceJ2000(utc.add(ttMinusUtc))`: the offset is added in integer microseconds before the one conversion to days, as the primary does.
- **The existing time hook stays the UT path's;** the TT path has its own.
- **Replay backup in the permanent ACC-5 test:** keyed by a test-local days-since-J2000 of `utc + ttMinusUtSeconds`, `(microsecondsSinceEpoch − 946728000000000) / 86400000000` (literal epoch, no production helper, as the accuracy-test convention requires), which is the same double the adapter computes. A key from the row's `jdTt` could miss by a rounding step.
- **Host proof of the C change:** a committed C check under `docs/spikes/ZOD-EPH-006/`, run by hand with gcc (red before, green after). It is not a CI test; the lasting gates are the device tests.
- **One device build:** `integration_test/backup_suite_test.dart` runs every backup device file, so the phone's test app is replaced once, not six times.
- **Position differences:** the 61 shared instants plus a grid every 5 days from 1900-01-01 to 2100-01-01.
- **`docs/spikes/ZOD-EPH-004-delta-t/measure_delta_t.dart`** reads the removed fixture. It is a dated spike tool: its header gets one line saying it runs only at commit `2ed8ad7` or earlier.

## File Structure

| File | Change |
|---|---|
| `native/astronomy_c/zodiann_astronomy_shim.{c,h}` | TT helper, TT entry, TT hook, shared body routine |
| `packages/ephemeris_astronomy/tool/{shim_scan,ffigen}.dart`, `lib/src/ffi/astronomy_bindings.g.dart` | guard rules; two new bindings |
| `packages/ephemeris_astronomy/lib/src/{body_state,astronomy_ephemeris,native_body_state_source}.dart` | TT call, dispatch, native members |
| `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart`, `lib/src/ephemeris/ephemeris_status.dart` | one table for both; backup labels |
| `apps/astro_mobile/test/ephemeris/time_conversion_parity_test.dart` (new) | both sources ask for the same time |
| `packages/ephemeris_astronomy/tool/gen_pre1972_time.dart` (new), `test/fixtures/ut_path_time_pre1972.json` (new), `apps/astro_mobile/integration_test/astronomy_ut_path_time.dart` (new, generated) | pre-1972 TT table |
| `apps/astro_mobile/integration_test/support/backup_reference.dart` (new) | the backup's rows of the shared dataset |
| `apps/astro_mobile/integration_test/{astronomy_time_path,backup_difference,backup_suite}_test.dart` (new) | device evidence |
| `docs/spikes/ZOD-EPH-006/{shim_time_check,measure_time_gap}.c` (new) | host check and dense measurement |

---

### Task 1: The shim's terrestrial-time path

**Files:**
- Create: `docs/spikes/ZOD-EPH-006/shim_time_check.c`
- Modify: `native/astronomy_c/zodiann_astronomy_shim.c`, `.h`; `packages/ephemeris_astronomy/tool/shim_scan.dart`, `tool/ffigen.dart`; regenerate `lib/src/ffi/astronomy_bindings.g.dart`
- Test: `packages/ephemeris_astronomy/test/shim_guard_test.dart`

**Interfaces — produces:**

```c
int zodiann_body_state_tt(int body, double tt_days, double* out);  /* same buffer, ids and status rules as zodiann_body_state; days of TT since J2000 */
int zodiann_test_time_for_tt(double tt_days, double* out);         /* ZODIANN_TIME_STATE_LENGTH doubles: UT days, then TT days, of the TT path */
static astro_time_t zodiann_time_from_tt(double tt_days);          /* the only TT builder */
```

`zodiann_body_state` and `zodiann_test_time_for_ut` keep their signatures.

- [ ] **Step 1: Write the host C check.** `shim_time_check.c` includes `zodiann_astronomy_shim.c`. Header comment: the compile command below, and that it is run by hand. Joins: `ut = (year − 2000) × 365.24217 + 14` for 1900, 1920, 1941, 1961, 1986, 2005, 2050. It exits 1 on the first failure and prints `OK: <checks>` otherwise. Checks:
  - Equivalence: for `ut` from −36524 to 36524 in steps of 97.3 days, skipping any within 1 day of a join: with `tt` from `zodiann_test_time_for_ut`, for all ten bodies `zodiann_body_state_tt(b, tt)` against `zodiann_body_state(b, ut)`: longitude within 1e-8°, position and velocity within 1e-9 of the vector's length.
  - Exact TT: for each join, TT from 50 ms below to 50 ms above `ut_join + ΔT(ut_join)/86400`, step 1e-9 days: `zodiann_test_time_for_tt` returns `out[1] == tt`.
  - Refusals: `body` −1 and 10, a NaN `tt_days`, a null `out`: non-zero status, a sentinel-filled buffer untouched.
- [ ] **Step 2: Run it to see it fail.** From the root, `<scratch>` being the session scratchpad:
  `gcc -O0 -ffp-contract=off -Inative/astronomy_c -Inative/astronomy_c/upstream -o <scratch>/shim_time_check docs/spikes/ZOD-EPH-006/shim_time_check.c -lm`
  Expected: fails, `zodiann_body_state_tt` / `zodiann_test_time_for_tt` undefined.
- [ ] **Step 3: Write the failing guard tests** in `shim_guard_test.dart`:
  - `bannedTimeCalls` reports `Astronomy_TerrestrialTime` and `Astronomy_SetDeltaTFunction`.
  - The statement `t.tt = tt_days;` inside the body of `zodiann_time_from_tt` is allowed once. Still reported: the same statement outside that function; a second copy inside it; `t.tt = tt_days + 1;` or `t.ut = tt_days;` inside it.
  - The project sources: one `Astronomy_TimeFromDays` call, one definition of each time helper, five `zodiann_time_from_ut` calls (count unchanged, sites changed: retarded instant, UT entry, TT helper, Moon-state hook, UT hook), and two `zodiann_time_from_tt` calls (TT entry, TT hook).
  - The TT helper body calls `zodiann_time_from_ut` and is defined after it and before its first use.
- [ ] **Step 4: Run them to see them fail:** in `packages/ephemeris_astronomy`, `dart test test/shim_guard_test.dart`.
- [ ] **Step 5: Implement.** In `shim_scan.dart`, add the two banned names and the single allowance (limit it to the located helper body; update the D12 comment). In the shim, rewrite the D12 comment above `zodiann_time_from_ut` and the header comment of the UT hook to describe both paths; the TT helper's comment says that calling `Astronomy_DeltaT_EspenakMeeus` matches the library's delta T only because the guard bans `Astronomy_SetDeltaTFunction`. The helper:

```c
static astro_time_t zodiann_time_from_tt(double tt_days)
{
    astro_time_t t;
    double ut = tt_days;
    int i;

    for (i = 0; i < 3; ++i)
        ut = tt_days - Astronomy_DeltaT_EspenakMeeus(ut) / 86400.0;
    t = zodiann_time_from_ut(ut);
    t.tt = tt_days;
    return t;
}
```

  Move the body of `zodiann_body_state` after its argument check into `static int zodiann_state_at(int body, astro_time_t t, double* out)`; the Moon function takes `astro_time_t t` and the Moon branch still returns before any `Astronomy_BaryState` call. The retarded instant becomes `zodiann_time_from_ut(t.ut - dist / C_AUDAY)` (on the UT path `t.ut` equals `ut_days`). Both entries validate their arguments, build the time and call `zodiann_state_at`. Comments state: why upstream's `Astronomy_TerrestrialTime` is not used (non-terminating inputs); why TT is set (delta T jumps leave TT values with no UT); that the solved UT is not civil time and is read only by back-dating.
- [ ] **Step 6: Confirm nothing reached reads UT physically.** In `upstream/astronomy.c`, `.ut` is read by `Astronomy_AddDays`, `Astronomy_MakeTime`, `Astronomy_CurrentTime`, `Astronomy_UtcFromTime`, `Astronomy_FormatTime`, `era` through `Astronomy_SiderealTime` (and its callers, `geo_pos` among them), `EarthRotationAxis`, `Astronomy_Search`, `FindAscent`, `InternalSearchAltitude`, `BruteSearchPlanetApsis` and `ShadowSemiDurationMinutes`. Trace `Astronomy_GeoVector`, `Astronomy_BaryState`, `Astronomy_Rotation_EQJ_ECT`, `Astronomy_SunPosition`, `Astronomy_EclipticGeoMoon` and the nutation and obliquity calls of `zodiann_moon_rate.c`: they reach `Astronomy_AddDays` as light-time back-dating (`Astronomy_CorrectLightTravel` under `Astronomy_GeoVector`, and `Astronomy_SunPosition`), which is expected (design sections 4 and 5); none may reach any other reader in this list. Record the result in the commit body. If one does, stop and report.
- [ ] **Step 7: Bindings.** Add both new functions to `_functions` in `tool/ffigen.dart`; in the package, `dart run tool/ffigen.dart`.
- [ ] **Step 8: Pass.** Compile as in Step 2 (exit 0) and run `<scratch>/shim_time_check`: `OK`. In the package, `dart test`: all pass. Root `dart test test/architecture`: all pass (the vendored guard included).
- [ ] **Step 9: Commit** `feat(ZOD-EPH-006): give the backup shim a terrestrial-time entry`.

---

### Task 2: The adapter asks for the same time as the primary

**Files:**
- Create: `apps/astro_mobile/test/ephemeris/time_conversion_parity_test.dart`
- Modify: `packages/ephemeris_astronomy/lib/src/body_state.dart`, `astronomy_ephemeris.dart`, `native_body_state_source.dart`, `lib/ephemeris_astronomy_native.dart`, `hook/build.dart` (comment); `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart`
- Modify (fakes and replay): `packages/ephemeris_astronomy/test/astronomy_ephemeris_test.dart`; `apps/astro_mobile/test/di/astronomy_swap_test.dart`, `test/di/supported_range_wrapping_test.dart`, `test/di/support/fake_ephemeris_dependencies.dart`, `test/accuracy/double_precession_test.dart`, `integration_test/astronomy_accuracy_test.dart` (`_CountingSource`)

**Interfaces — consumes:** Task 1's bindings; `ephemerisTimeFor`, `LeapSecondTable`.

**Interfaces — produces:**

```dart
// BodyStateSource
BodyState bodyState(Body body, DateTime utc);                    // UT path
BodyState bodyStateTt(Body body, double ttDaysSinceJ2000);       // TT path
// AstronomyEphemeris
AstronomyEphemeris({required BodyStateSource source, LeapSecondTable? leapSeconds});
// NativeBodyStateSource
BodyState bodyStateTt(Body body, double ttDaysSinceJ2000);
({int status, List<double> buffer}) rawBufferTtForTesting(Body body, double ttDaysSinceJ2000, {int guardDoubles = 0, int? shimIdOverride});
List<double> timeTtForTesting(double ttDaysSinceJ2000, {int guardDoubles = 0});  // [ut, tt]
```

Native errors as `bodyState`: `ArgumentError` for `Body.node`, `StateError` for a non-zero status (a non-finite TT).

- [ ] **Step 1: Failing adapter tests** (`astronomy_ephemeris_test.dart`; `_FakeSource` records `ut` calls as `(body, utc)` and `tt` calls as `(body, days)`):
  - `before 1972 every body goes to the UT call with the instant`: 1899-12-31T12:00Z and 1971-12-31T23:59:59.999999Z; no TT call.
  - `from 1972 the TT of the leap-second table goes to the TT call`: 1972-01-01T00:00:00Z gives exactly `daysSinceJ2000(utc.add(const Duration(microseconds: 42184000)))`; 2026-11-21T06:00Z and 2100-01-01T12:00Z give the offset 69 184 000 µs; no UT call.
  - `a different leap table changes the TT passed`: one step (1972-01-01, 50), `validUntil` 1973: offset 82 184 000 µs at 1972-06-01 and, held, at 2000-01-01.
  - The existing tests (one call per position, ten bodies, node, range edges) count both calls.
- [ ] **Step 2: Failing parity test** (new file). A recording `SwissCalculationSource` and a recording `BodyStateSource`. Instants: for every step of `LeapSecondTable.bundled` and for `validUntil`, one microsecond before, at, and one after; 1899-12-31T12:00Z, 1950-01-01Z, 2099-12-31T23:59:59Z, 2100-01-01T12:00Z.
  - `both sources use Universal Time for the same instants and the same TT otherwise`: for each instant, either both made the UT call with that instant, or both made the TT call and `((days + 2451545.0) − julianDay).abs() * 86400e3 <= 1` (milliseconds).
  - `each leap step reaches both sources`: for every step after the first, the TT one microsecond before and at the step differ by 1.000001 s within 1 ms, in both.
  - `either binding asks for the same time`: through `ephemerisOverrides` with `swissLoads` true, then false with `backupLoads` true, `position(Body.mars, t)` at the instants within 1900 to 2100-01-01T12:00Z gives the same comparison. This is criterion 6.
- [ ] **Step 3: Run both to see them fail:** `dart test test/astronomy_ephemeris_test.dart` in the package; `flutter test test/ephemeris/time_conversion_parity_test.dart` in the app. Expected: the package test does not compile (`leapSeconds`, `bodyStateTt`); the parity test, which passes no `leapSeconds` to the backup adapter, compiles and fails on its assertions (the backup makes the UT call from 1972).
- [ ] **Step 4: Implement.** The adapter switches exhaustively on `ephemerisTimeFor(utc, table: _leapSeconds)` after the node and range checks. `ephemeris_wiring.dart` passes one `LeapSecondTable.bundled` value to both adapters; the library probe stays `bodyState(Body.sun, DateTime.utc(2000))`. Native source: the new members reuse `_call` and `_callHook`; `daysSinceJ2000` is still called only in `_utDays`. Rewrite the adapter's "Time" documentation section (design sections 5 and 7), and the stale "host code never imports" comments: the app wiring imports the native library on the host; host code must not call it. State in the native source that the vectors' rates are per day of TT.
- [ ] **Step 5: Update the fakes.** Each fixed fake gains `bodyStateTt` returning what `bodyState` returns; `_CountingSource.bodyStateTt` increments `calls` and forwards to `_native.bodyStateTt`. `_ReplayBackup` keeps a UT map for rows before 1972 and a TT map keyed by a private test-local function applying the literal formula of the Decisions to `utc.add(Duration(microseconds: (row.ttMinusUtSeconds * 1e6).round()))`; it does not import `daysSinceJ2000`. A missing row still throws. Change no pinned string, tolerance or row count in `double_precession_test.dart`.
- [ ] **Step 6: Pass:** the two files of Step 3; `dart test` in the package; `flutter test test/di test/ephemeris test/accuracy` in the app; `dart test test/architecture` at the root.
- [ ] **Step 7: Commit** `feat(ZOD-EPH-006): convert time in the backup as the primary does`.

---

### Task 3: The backup reports the same time basis

**Files:** modify `apps/astro_mobile/lib/src/ephemeris/ephemeris_status.dart`; test `apps/astro_mobile/test/ephemeris/ephemeris_status_test.dart`.

**Interfaces — produces:** `ReportedTimeBasis` has exactly `historicalDeltaT`, `publishedLeapSeconds`, `assumedContinuousUtc`.

- [ ] **Step 1: Failing test.** The four rows of the primary group (1971-12-31, 2000, 2027-06-28, 2030) run for `primary` and `backup` with the same basis; `dataStatusAt` equals the row's status for the primary and is null for the backup. Replace `the backup uses its own delta T and reports no data status`; update the file's header comment.
- [ ] **Step 2:** `flutter test test/ephemeris/ephemeris_status_test.dart`: the backup rows fail.
- [ ] **Step 3: Implement:** one switch arm for `primary || backup`; remove `backupOwnDeltaT`; document why `dataStatusAt` stays primary-only (it describes the Swiss delta T table).
- [ ] **Step 4:** Rerun: pass. `git grep --untracked -n backupOwnDeltaT -- apps packages test` prints nothing (exit 1).
- [ ] **Step 5: Commit** `feat(ZOD-EPH-006): report the same time basis for the backup`.

---

### Task 4: The pre-1972 difference, recorded

**Files:**
- Create: `packages/ephemeris_astronomy/tool/gen_pre1972_time.dart`, `test/fixtures/ut_path_time_pre1972.json`, `test/ut_path_time_test.dart`; `apps/astro_mobile/integration_test/astronomy_ut_path_time.dart` (generated), `test/astronomy_ut_path_time_match_test.dart`; `docs/spikes/ZOD-EPH-006/measure_time_gap.c`
- Modify: `packages/ephemeris_astronomy/tool/tt_grid.c` (header comment names the new caller)

**Interfaces — produces:**

```dart
const astronomyUtPathTimes = <({String utc, double utDays, double ttDays})>[ /* 22 */ ];
```

Fixture: `{source, instants, entries: [{utc, utDays, ttDays}]}`. The tool takes the instants of `reference_dates.json` within the backup's range (`backupInstants`) for which `ephemerisTimeFor` is `UniversalTime`, computes `utDays` with `daysSinceJ2000`, asks `tt_grid.c` (the gcc compile and parse of `fetch_horizons_tt_reference.dart`'s `_libraryTimes`, copied here; the original is deleted with its tool in Task 5) for TT, and writes both files. No network.

- [ ] **Step 1: Failing tests.**
  - Package: 22 entries; their instants equal the distinct instants of `horizons_reference.json` entries before 1972; `utDays == daysSinceJ2000(utc)`; for each, `gap = (ttDays − utDays) × 86400 − ttMinusUtSeconds` (the dataset's, the primary's) satisfies `gap.abs() <= 1.21`.
  - App: the const list equals the fixture, entry for entry.
- [ ] **Step 2:** In the package, `dart test test/ut_path_time_test.dart`; in the app, `flutter test test/astronomy_ut_path_time_match_test.dart`. Expected: both fail (files missing).
- [ ] **Step 3:** Write the tool; in the package, `dart run tool/gen_pre1972_time.dart`; then `dart format` the generated Dart file.
- [ ] **Step 4:** Rerun the two commands of Step 2: pass. Note the largest gap and its instant for the decision record. A gap over 1.21 s is a finding: stop.
- [ ] **Step 5: Dense measurement.** `measure_time_gap.c` samples every 6 hours from 1899-12-31T12:00Z to 1972-01-01 and prints the largest signed `ΔT(Espenak–Meeus) − ΔT(Swiss, swe_deltat_ex with SEFLG_SWIEPH and the packaged files)` with its date, the rms, and both values one microsecond before 1972 beside 42.184 s. Compile command in the header (the vendored sources `swedate swehouse swejpl swemmoon swemplan sweph swephlib swecl swehel` and `upstream/astronomy.c`, `-lm`, output in the scratchpad); argument: `packages/ephemeris_swiss/assets/ephe`. Expected: −1.2090 s at 1906-01-10, rms 0.4328 s, Espenak–Meeus 42.2096 s.
- [ ] **Step 6: Commit** `test(ZOD-EPH-006): record the pre-1972 delta T difference`.

---

### Task 5: ACC-2 on the shared dataset

**Files:**
- Create: `apps/astro_mobile/integration_test/support/backup_reference.dart`, `apps/astro_mobile/test/backup_reference_test.dart`
- Modify: `integration_test/astronomy_accuracy_test.dart`, `astronomy_speed_vs_swiss_test.dart`, `astronomy_retarded_velocity_test.dart`; `packages/ephemeris_astronomy/test/horizons_backup_tool_test.dart`; `docs/spikes/ZOD-EPH-004-delta-t/measure_delta_t.dart` (header line)
- Delete: `packages/ephemeris_astronomy/test/fixtures/reference_longitudes_tt.json`, `tool/fetch_horizons_tt_reference.dart`, `test/reference_tt_fixture_test.dart`; `apps/astro_mobile/integration_test/astronomy_reference_longitudes_tt.dart`, `test/astronomy_reference_longitudes_tt_match_test.dart`

**Interfaces — produces:**

```dart
const double backupToleranceArcseconds = 60;   // ACC-2
List<HorizonsReference> backupReference();     // rows from 1899-12-31T12:00Z to 2100-01-01T12:00Z
```

- [ ] **Step 1: Failing host test** `backup_reference_test.dart`: 610 rows, 61 distinct instants, ten bodies, first instant 1899-12-31T12:00:00Z, last 2100-01-01T12:00:00Z; the bounds equal the `coveredRange` of an `AstronomyEphemeris` over a fake source; `backupToleranceArcseconds == 60` and differs from `horizonsToleranceArcseconds`. In the app, `flutter test test/backup_reference_test.dart`. Expected: it does not compile (the support file is missing). Write the support file; rerun: pass.
- [ ] **Step 2: ACC-2 gate** (`astronomy_accuracy_test.dart`): delete the D12 fixture-pin group (Task 6 pins both paths); the gate calls the port for every row of `backupReference()`, asserts 610 rows and ten bodies, and each body's maximum `<= backupToleranceArcseconds`; it prints per body `ACC-2 <body> max <x> arcsec at <utc>; UT-asked (informational) max <y>` (the UT fixture, as before). The "comparison itself" tests use `backupToleranceArcseconds`. Rewrite the header: what is compared, and design section 8's two limits.
- [ ] **Step 3: Speed test.** Instants from `backupReference()` minus the eight named ones (still 53). `ttDaysOf` returns, by `ephemerisTimeFor(utc)`: `daysSinceJ2000(utc.add(ttMinusUtc))`, or `_native.timeForTesting(utc)[1]` for `UniversalTime`. The test "the hook TT and the Swiss TT call are the same instant" asserts `_native.timeTtForTesting(ttDaysOf(utc))[1]` equals `ttDaysOf(utc)` within 1e-9 days, then compares the two `calcTt` calls as now. Update the header. No bound or sample changes.
- [ ] **Step 4: Retarded velocity.** Replace the port with `const NativeBodyStateSource().bodyState(c.body, c.utc)` and `eclipticLongitudeRateDegreesPerDay(x: …, y: …, vx: …, vy: …)`; keep every case, value and tolerance; the header says why it calls the UT entry.
- [ ] **Step 5: Remove the old fixture path.** Delete the five files. Trim `horizons_backup_tool_test.dart` to the UT tool (drop the TT import, `_runTt`, the TT URL expectation and the TT tool's loop entry; rewrite the header comment to name only `tool/fetch_horizons_reference.dart`); keep the download and header tests. `git grep --untracked -n "reference_longitudes_tt\|fetch_horizons_tt_reference\|astronomyTt" -- apps packages tool test` prints nothing (exit 1).
- [ ] **Step 6: Pass:** `dart test` in the package; `flutter test` on `test/backup_reference_test.dart` and the match tests in the app; lint.
- [ ] **Step 7: Commit** `test(ZOD-EPH-006): judge the backup against the shared Horizons dataset`.

---

### Task 6: The new device tests

**Files:** create `apps/astro_mobile/integration_test/astronomy_time_path_test.dart`, `backup_difference_test.dart`, `backup_suite_test.dart`. No host red step: these need the native libraries; Task 1's C check proved the shim.

- [ ] **Step 1: `astronomy_time_path_test.dart`** (production `NativeBodyStateSource` and `AstronomyEphemeris`):
  - `the TT entry equals the UT entry at the same library time`: instants every 97 days from 1900-01-01 to 2099-12-31 plus one microsecond before, at, and after every leap step, `validUntil` and 1972; skip any within 1 day of a delta T join. For `[ut, tt] = timeForTesting(utc)`, all ten bodies: `bodyStateTt(b, tt)` against `bodyState(b, utc)`: longitude within 1e-8°, vectors within 1e-9 of their length. This shows the planets' back-dating follows the TT.
  - `the TT path keeps exactly the TT it is given`: for the same list's conversion TT (from 1972) and for TT from 5e-7 days below to 5e-7 above `−5099.39038 + 54.8728/86400` in steps of 5e-9: `timeTtForTesting(tt)[1]` within 1e-9 days of `tt`, and `(tt − ut) × 86400` between 30 and 210.
  - `before 1972 the UT path is the recorded one`: for the 22 `astronomyUtPathTimes`, `timeForTesting` gives `utDays` within 1e-9 days and `ttDays` within 1 ms.
  - `from 1972 the adapter calculates at the shared conversion`: at 1972-01-01, 2027-06-28 and 2099-12-31T23:59:59Z, for all ten bodies the port's longitude equals `bodyStateTt(b, daysSinceJ2000(utc.add(ttMinusUtc))).longitude`; at the last instant the Moon differs from `bodyState(Body.moon, utc)` by more than 60″.
  - `the ends of the range succeed`: Sun and node at 1899-12-31T12:00Z and 2100-01-01T12:00Z.
  - `the TT entry refuses what it cannot compute`: ids −1 and 10 and a NaN TT: non-zero status, the buffer all sentinel (`guardDoubles: 4`); `Body.node` throws `ArgumentError`; `bodyStateTt(Body.sun, double.nan)` throws `StateError`; a good call writes `bodyStateLength` doubles and no guard double; `timeTtForTesting` writes `timeStateLength`.
- [ ] **Step 2: `backup_difference_test.dart`** (criterion 5). Both production adapters, the Swiss one over `installTestSwissData()`. Instants: the distinct instants of `backupReference()` and `DateTime.utc(1900).add(Duration(days: 5 * k))` up to 2100-01-01 (14 610 grid instants). For each of the ten bodies, in arcseconds with the instant: from 1972, adapter against adapter (identical TT: the models alone); before 1972, adapter against adapter (with the delta T gap) and Swiss `calcTt` at the backup's UT-path TT (flags `swissAdapterFlags`, data files required) against the backup (the models alone). Print `DIFF <body> from1972 <a> at <utc>; before1972 <b> at <utc>; before1972-sameTT <c> at <utc>`. Assert: every call succeeds, the sample counts per period are equal for all bodies, and every maximum `<= backupToleranceArcseconds`. The test is declared with `timeout: const Timeout(Duration(minutes: 20))` and awaits `Future<void>.delayed(Duration.zero)` every 100 instants, so the app keeps answering Android and the 20-minute timeout can act. Header: the 60″ assertion is a sanity ceiling, not an ACC-2 or criterion 5 bound; the primary applies gravitational deflection and the backup does not, so differences near solar conjunction include it.
- [ ] **Step 3: `backup_suite_test.dart`:** one `group` per file calling its `main()`: `astronomy_accuracy`, `astronomy_time_path`, `astronomy_moon_derivative`, `astronomy_retarded_velocity`, `astronomy_speed_vs_swiss`, `backup_difference`, `swiss_startup` (last: it deletes the data directory the speed test copies into).
- [ ] **Step 4:** Root lint exit 0. From `apps/astro_mobile`: `flutter build apk --debug --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/backup_suite_test.dart` succeeds and `aapt2 dump packagename build/app/outputs/flutter-apk/app-debug.apk` prints `com.zodiann.app.devicetest`. No device command.
- [ ] **Step 5: Commit** `test(ZOD-EPH-006): add the backup time-path and difference device tests`.

---

### Task 7: Review and host verification

- [ ] **Step 1: Independent review** of the branch's code and tests (`2ed8ad7..HEAD`) by a fresh reviewer (superpowers:requesting-code-review); fix important findings, test first for defects. A changed shim reruns Task 1 Step 8; a changed device file reruns Task 6 Step 4.
- [ ] **Step 2: Verify** (superpowers:verification-before-completion), one process at a time, recording counts, exit codes and the head: `dart run melos run lint`; `dart run melos exec --concurrency=1 --dir-exists=test --no-flutter -- dart test`; `dart run melos exec --concurrency=1 --dir-exists=test --flutter -- flutter test`; `dart test test/architecture`; the Task 1 C check. All exit 0 with no failing test. If a run is interrupted, rerun only what did not run.
- [ ] **Step 3:** `git diff --stat main..HEAD -- native/astronomy_c/upstream native/swisseph packages/ephemeris_swiss packages/astro_core assets` prints nothing.

---

### Task 8: The phone run

Needs the owner: which phone, connected, awake and the app in front (duration not measured; the speed test alone is allowed 40 minutes; the owner sets the screen timeout), and approval to remove an installed `com.zodiann.app.devicetest`.

- [ ] **Step 1:** Build the reviewed head as in Task 6 Step 4.
- [ ] **Step 2:** Follow [`2026-11-29-zod-crs-002-crossing-solver-design.md`](../superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md), "Phone testing: no data loss", steps 3 to 8, with this APK. An installed test app stops step 4: ask the owner to remove it, and confirm it is absent for every user. Before `am start`, ask for the screen to stay on; stream the process's log to a scratchpad file (never committed).
- [ ] **Step 3:** Pass: `All tests passed!`. Record the test count, every `ACC-2`, `DIFF` and speed line, the device model, Android version and ABI, the head, and that `com.zodiann.app`'s facts are unchanged (absent counts as a fact).
- [ ] **Step 4:** On anything else: a sleeping phone or a cut-off log is no result. A failing bound or test is investigated with superpowers:systematic-debugging and reported before anything changes. Without a passing run Task 9 records the task **In Progress**.

---

### Task 9: Records and pull request

| Document | Change |
|---|---|
| `docs/decisions/ZOD-EPH-006-backup-time-scale.md` (new) | the conversion for the backup; the shim mechanism and its measurements; before 1972: the policy, the dense figures, the 22-instant maximum, the 26 ms step at 1972, the library's delta T jumps as TT steps; position differences per body (the `DIFF` lines); ACC-2 per-body maxima beside ZOD-TST-001's 61-instant device maxima ([design](../superpowers/specs/2026-11-26-zod-tst-001-horizons-reference-design.md) section 15: 1.985, 3.399, 10.883, 11.616, 10.015, 6.488, 11.493, 11.029, 17.590, 8.169″, Sun to Pluto), as the reviewed change of figures; the limits |
| `docs/decisions/ZOD-EPH-002-time-scale.md` | dated update: the backup adopts the conversion (sections 7 and 9) |
| `packages/ephemeris_astronomy/lib/src/astronomy_ephemeris.dart` | the position-accuracy figures in its documentation, if the run changes them |
| ZOD-EPH-006 task file | tick the verified criteria with evidence; status; wording unchanged. Notes line: for criterion 7 no fixture is regenerated and no new Horizons request is made; the ACC-2 gate reads the shared Horizons dataset (ZOD-TST-001) for the 61 in-range instants at 60″, and the reviewed change of figures is the per-body maxima in the decision record |
| ZOD-TST-005 task file, Notes | the ACC-2 device gate now reads the shared dataset at 60″ for the 61 in-range instants; the three later instants and the node stay with that task; its earlier delta T question and tool hardening note: the TT tool is gone, the UT tool remains |
| ZOD-TST-017, ZOD-NFR-017, ZOD-EPH-007, ZOD-WHL-021, ZOD-XLS-013 Notes | ACC-2 runs on a phone only; the backup reports the same time basis; both adapters get the same table instance; the backup now has the leap steps, a 26 ms step at 1972 and small pre-1972 steps |
| `docs/development/TASKS.md` | status |
| `docs/PROGRESS.md` | Project Status, Completed Tasks, Current Task, Next Recommended Task, Blockers (close the backup far-future delta T items; open item: the backup library's unsynchronised state, no owning task), Architecture Conventions (run `backup_suite_test.dart` on a phone after a change to the shim, the backup adapter, the vendored astronomy-engine or the time conversion), Technical Decisions, Verification, Git State (also: [PR #78](https://github.com/yoadazani/zodiann/pull/78) is merged) |

Without a passing phone run, record every device figure as outstanding, tick no criterion that depends on it and close no blocker.

- [ ] **Step 1:** Make the changes.
- [ ] **Step 2:** Search `git log -p main..HEAD` for device identifiers and personal data; stop if found.
- [ ] **Step 3:** Commit `docs(ZOD-EPH-006): record verification`; push; `gh pr create` into `main`; commit `docs(ZOD-EPH-006): record PR link`; push. No merge.

## Acceptance criteria

| Criterion | Verified by |
|---|---|
| 1. Same TT within 1 ms from one definition, from 1972 | Task 2 parity test; Task 6 time-path tests |
| 2. Pre-1972 policy documented, difference measured | Task 4; Task 6 UT pin; the decision record |
| 3. After the table's validity end, same label | Tasks 2 and 3 |
| 4. Tests at 1972, leap steps, validity end, far future, both sources | Task 2; Task 6; the existing primary tests |
| 5. Per-body position differences | Task 6 `backup_difference_test.dart`, Task 8 |
| 6. Fallback changes no time handling | Task 2 `either binding asks for the same time` |
| 7. ACC-2 passes; no fixture regenerated (shared dataset), changed figures reviewed | Task 5, Task 8, the decision record |

---

## Plan review

### Round 1 (2026-12-01): needs a user decision, with corrections

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The ACC-2 "before" figures mixed in 53-instant values, so Mars and Jupiter changes would be blamed on this task | Applied: the 61-instant device maxima (checked against their source) |
| C2 | Critical | `aapt2` and `adb` are not on `PATH` | Applied: Global Constraints |
| I1 | Important | `grep -rn … finds nothing` matches ignored build output | Applied: `git grep --untracked` |
| I2 | Important | The permanent ACC-5 replay would build its key with a production helper | Applied: test-local literal formula |
| I3 | Important | Criterion 7 says "regenerated fixtures"; the records did not account for it | Applied: task note and criteria table |
| M1 | Minor | The list of `.ut` readers was incomplete | Applied |
| M2 | Minor | Shim comments would become false | Applied |
| M3 | Minor | The parity test's expected failure was wrong | Applied |
| M4 | Minor | The counting fake could not follow the fixed-fake rule | Applied |
| M5 | Minor | "Moved here" would break the tool that still exists; two steps named no command | Applied |
| M6 | Minor | A synchronous loop defeats its timeout; the 60″ ceiling was unexplained | Applied |
| M7 | Minor | Records without a passing phone run were conditional only on status | Applied |
| M8 | Minor | Two imprecise references | Applied |
| U1 | Needs user decision | One bundled device build against the design's "one test file at a time" | Decided: one bundled build; design section 8 updated |

### Round 2 (2026-12-01): approve after corrections

Round 1's findings are resolved; three of them led to the follow-ups R2-I1, R2-M3 and R2-M4.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-I1 | Important | Task 1 Step 6 would stop on the expected light-time back-dating through `Astronomy_AddDays` | Applied |
| R2-M1 | Minor | The backup tool test's header still named the removed tool | Applied |
| R2-M2 | Minor | One failing-test step named no command or failure reason | Applied |
| R2-M3 | Minor | The parity test's expected failure was still two alternatives | Applied |
| R2-M4 | Minor | The difference test's timeout was only implied | Applied |
| R2-M5 | Minor | The design still described the older replay key | Applied: design section 6 |

Open items: none.
