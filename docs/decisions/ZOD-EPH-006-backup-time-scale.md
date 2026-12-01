# ZOD-EPH-006: the backup source's time conversion

> Implemented by ZOD-EPH-006; verified on the host and on an arm64 Android phone, 2026-12-01 (section 7). The x86_64 emulator and iOS are unverified. Applies the [ZOD-EPH-002 conversion](ZOD-EPH-002-time-scale.md) to the astronomy-engine backup.

## 1. Decision

Both position sources turn a UTC instant into time the same way, from one definition (`ephemerisTimeFor` in `astro_core`, over one `LeapSecondTable` that the wiring gives to both adapters).

| Requested UTC instant | Primary (Swiss Ephemeris) | Backup (astronomy-engine) | Basis label (both) |
|---|---|---|---|
| before 1972-01-01T00:00:00Z | Universal Time, its library's delta T | Universal Time, **its own library's delta T** | historical ΔT |
| from 1972, before the table's validity end | `TT = UTC + (TAI − UTC) + 32.184 s` | the same TT | published leap seconds |
| at or after the validity end | the last offset held | the same TT | assumes continuous UTC |

The delta T data status (observed, estimated, forecast) stays primary-only: it describes the table inside the Swiss library.

## 2. How the backup is given a TT

astronomy-engine keeps UT and TT in one value and, while it back-dates for light time (`Astronomy_AddDays`), derives TT from UT again with its delta T model. The shim's TT entry (`zodiann_body_state_tt`) therefore solves, in three fixed steps, for the library UT whose delta T lands on the wanted TT, builds the time through the UT helper, and sets TT to exactly the requested value.

* No global state, no second leap-second table, no change to the vendored sources. The solved UT is not civil time; of the upstream functions the shim reaches, only `Astronomy_AddDays` reads it.
* `Astronomy_TerrestrialTime` is not used: its loop did not finish in 100 iterations for one of 5,332,154 inputs from 1900 to 2100. A source guard bans it and `Astronomy_SetDeltaTFunction`.
* TT is set exactly because the library's delta T polynomials jump; where they jump upward some TT values have no matching UT. From 1972 that is 9.9 ms in January 1986. There the Moon and the frame use the exact TT, and the planets' light-time back-dating uses the solved UT, up to about 10 ms away.
* Against the alternative of installing a constant replacement delta T function, measured on the host over 44,794 instants from 1972 to 2100 including every leap step: longitude within 0.003″ (Moon 0), speed within 1e-8°/day.

## 3. Before 1972

The policy is the same for both sources (the UTC input is read as Universal Time and the source's historical delta T applies) and needs no Swiss library at run time. The two models differ.

| Measure | Value |
|---|---|
| Largest TT difference, backup − primary, every 6 hours from 1899-12-31T12:00 to 1972 | −1.2090 s on 1906-01-10 (about 0.7″ of Moon) |
| Root mean square of the same | 0.4328 s |
| Largest at the 22 reference instants before 1972 | −1.158 s at 1905-01-01 |
| TT − UTC step at 1972-01-01, backup | 42.2096 s to 42.184 s (26 ms) |
| TT − UTC step at 1972-01-01, primary | 42.2300 s to 42.184 s (46 ms) |

Sources: [`measure_time_gap.c`](../spikes/ZOD-EPH-006/measure_time_gap.c) (host), `packages/ephemeris_astronomy/test/fixtures/ut_path_time_pre1972.json`.

The backup keeps its library's delta T joins as small steps in TT as a function of UTC before 1972: 1900 (−88 ms), 1920 (+12 ms), 1941 (+1 ms), 1961 (+30 ms). From 1972 it has the primary's leap-second steps and none of those joins.

## 4. Position differences between the two sources

Largest longitude difference per body, in arcseconds, on the phone (`backup_difference_test.dart`; the 61 reference instants and every 5 days from 1900 to 2100; 9,388 instants from 1972 and 5,281 before). "Same TT" asks Swiss Ephemeris at the backup's TT, so it holds the astronomical models alone.

| Body | From 1972 (same TT) | Before 1972 (with the ΔT gap) | Before 1972, same TT |
|---|---|---|---|
| Sun | 2.294 | 2.176 | 2.175 |
| Moon | 3.879 | 4.591 | 5.030 |
| Mercury | 12.354 | 12.058 | 12.060 |
| Venus | 20.463 | 19.012 | 19.018 |
| Mars | 12.667 | 11.130 | 11.130 |
| Jupiter | 10.240 | 9.968 | 9.968 |
| Saturn | 12.962 | 10.718 | 10.716 |
| Uranus | 12.114 | 7.665 | 7.665 |
| Neptune | 18.968 | 18.036 | 18.036 |
| Pluto | 8.457 | 3.493 | 3.493 |

Each figure is a maximum over its instants, so the columns need not occur at one instant. The primary applies gravitational deflection of light and the backup does not.

## 5. ACC-2: the changed figures

The backup is judged against the shared JPL Horizons dataset (ZOD-TST-001) for its 61 in-range instants at 60″. Its own Terrestrial Time fixture, whose TT came from the library's delta T, and the tool that fetched it were removed; no fixture was regenerated and no new Horizons request was made. Largest error per body, arcseconds:

| Body | Before (ZOD-TST-001, backup's own TT) | After (shared dataset) |
|---|---|---|
| Sun | 1.985 | 1.984 |
| Moon | 3.399 | 2.923 |
| Mercury | 10.883 | 10.884 |
| Venus | 11.616 | 11.616 |
| Mars | 10.015 | 10.013 |
| Jupiter | 6.488 | 6.488 |
| Saturn | 11.493 | 11.493 |
| Uranus | 11.029 | 11.029 |
| Neptune | 17.590 | 17.589 |
| Pluto | 8.169 | 8.169 |

Asked at UTC instants instead, the backup's Moon was up to 78.599″ from Horizons before this change and is within 2.918″ after it.

## 6. Limits

* From 1972 the ACC-2 reference TT comes from the shared conversion, so that gate cannot show an error in the conversion; `packages/ephemeris_swiss/test/horizons_reference_time_test.dart` covers it.
* Before 1972 the dataset's TT is the primary's, so those ACC-2 rows compare instants up to 1.21 s apart.
* The backup library's unsynchronised global state is unchanged: concurrent calls from several isolates can return a wrong Pluto position. No task owns it yet.
* The retarded-velocity device cases call the Universal Time entry, where their frozen values were computed.
* The speed comparison with Swiss Ephemeris samples the same 53 reference instants and dense sets as before.

## 7. Verification (2026-12-01, code head `e5dff46`)

* Host: lint; Dart tests 1,423 passed; Flutter tests 1,557 passed, 4 skipped; `test/architecture` 313 passed; [`shim_time_check.c`](../spikes/ZOD-EPH-006/shim_time_check.c) `OK: 84583 checks`.
* Phone (Galaxy A51, Android 13, arm64-v8a; `backup_suite_test.dart` as `com.zodiann.app.devicetest`): all 42 tests passed in 42 s. Time paths: at 841 instants the TT entry equals the UT entry exactly. Speed against Swiss at the same TT: every frozen bound held, no sign mismatch (largest Moon 0.000573°/day against 0.0007; Mercury 0.000784 against 0.0012); every station found, the largest offset 758.7 minutes (Pluto) against one day.

## 8. Notes for other tasks

| Task | Note |
|---|---|
| ZOD-TST-005 | the ACC-2 device gate now reads the shared dataset |
| ZOD-TST-017 | ACC-2 runs on a phone only |
| ZOD-NFR-017 | the backup reports the same time basis as the primary |
| ZOD-EPH-007 | the wiring gives both adapters one leap-table instance |
| ZOD-WHL-021, ZOD-XLS-013 | the backup's steps in TT (section 3) |

Update 2026-12-01 (ZOD-TST-017): ACC-2 also runs in CI, over the shim built on the runner (`packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart`); the Android library is still compared only on a phone.
