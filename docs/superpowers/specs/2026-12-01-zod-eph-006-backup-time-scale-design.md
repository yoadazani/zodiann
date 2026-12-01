# ZOD-EPH-006: one time conversion for both position sources (design)

Task: [ZOD-EPH-006](../../development/computation-engine/ZOD-EPH-006-align-the-backup-source-time-scale-conversion-with-the-primary.md). Time conversion it adopts: [ZOD-EPH-002 record](../../decisions/ZOD-EPH-002-time-scale.md).

## 1. Intent

The astronomy-engine backup applies its own delta T to every instant, so switching sources changes time handling: at 2100 it is about 133 s (78″ of Moon) from the primary. After this task both sources turn a UTC instant into time the same way.

## 2. Goals, non-goals, anti-goals

* **Goals:** the seven acceptance criteria.
* **Non-goals:** the primary source; `EphemerisPort`; the backup's covered range; the specification; iOS; a lock around the backup library's unsynchronised state (it stays an open item that needs its own task).
* **Anti-goals:** a second copy of the leap-second table; global delta T state in the native library; any change to the vendored upstream sources; a loosened tolerance or frozen figure.

## 3. Decisions

| Subject | Decision |
|---|---|
| From 1972 | the existing `ephemerisTimeFor` (`astro_core`) decides TT for both sources, with the same leap-table instance and the same basis labels |
| Before 1972 | same policy: the UTC input is treated as Universal Time and **each library applies its own historical delta T**. The backup's path there is unchanged. The TT difference is measured and recorded |
| ACC-2 gate | the backup is judged against the shared Horizons dataset (ZOD-TST-001), restricted to its covered range. The backup's own TT fixture and the tool that fetched it are removed. No new Horizons requests |
| Library lock | not in this task |

## 4. Approaches to giving the backup a chosen TT

The library keeps both UT and TT in one value and, inside light-time correction (`Astronomy_AddDays`), derives TT from UT again with its delta T function. Overwriting TT alone would therefore move the Moon and leave the Sun and planets on the old time.

| Approach | What it does | Trade-off |
|---|---|---|
| **S (chosen)** | solve for the library UT whose delta T lands on the wanted TT, then set TT exactly | no global state; the leap table stays in Dart; back-dating runs on the library's smooth delta T |
| H | install a replacement delta T function in the library | global mutable state in a library already unsafe across threads; a constant offset must be set per call, or the leap table copied into C |
| L | the library's `Astronomy_TerrestrialTime` | **rejected: its loop does not terminate for some inputs** |

Measured on the host (vendored sources, gcc, 2026-12-01; scratch programs, to be replaced by the task's tests):

* **S against H** (constant offset), ten bodies, 44,794 instants from 1972 to 2100 including every leap step: longitude within 0.003″ (Moon 0), speed within 1e-8°/day. The largest differences are just after the library's January 2005 delta T join.
* **L:** one of 5,332,154 inputs from 1900 to 2100 did not finish in 100 iterations (the 1e-12 day tolerance is below the spacing of doubles there).
* **Why TT is set exactly:** the library's delta T polynomials jump. Where they jump upward some TT values have no matching UT: 12.4 ms (1920), 0.9 ms (1941), 29.6 ms (1961), 9.9 ms (1986). Only 1986 falls from 1972 on; it would break the 1 ms criterion. Three solving steps reach about 3e-7 s elsewhere.

## 5. Design

**Native shim** (project-authored files only):

* One helper builds a time from TT: a fixed number of solving steps for UT, the time built through the existing UT helper, then TT set to the requested value. It is the only place allowed to write `.tt`.
* A second entry point takes TT days; the existing UT entry point keeps its signature. Both share one body routine. The light-time retarded instant is derived from the time's UT, so the UT path is numerically unchanged.
* A test hook reports the UT and TT the TT path assigns.
* The solved UT is not civil time. It is read only by back-dating; nothing the shim reaches uses it for Earth rotation (the plan must confirm this against the source).
* The source guard also bans `Astronomy_TerrestrialTime` and `Astronomy_SetDeltaTFunction`, and its call counts are updated deliberately.

**Dart:** `BodyStateSource` gets a UT call and a TT call, as `SwissCalculationSource` has. `AstronomyEphemeris` takes an optional `LeapSecondTable` and dispatches exhaustively on `ephemerisTimeFor`. `ephemeris_wiring.dart` gives both adapters the same table.

**Status:** `ReportedTimeBasis.backupOwnDeltaT` is removed; the backup reports the same three labels as the primary. `dataStatusAt` stays primary-only (it describes the Swiss delta T table).

## 6. Known differences after the change

* Before 1972 the two sources' TT differs by at most 1.21 s (1906-01-10), rms 0.43 s (host, six-hourly samples from 1899-12-31), about 0.7″ of Moon.
* At 1972-01-01 the backup's TT − UTC steps from 42.210 s to 42.184 s (26 ms; the primary's step is 46 ms).
* Before 1972 the backup keeps its library's delta T jumps as small steps in TT, including the downward one at 1900 (88 ms).
* From 1972 the backup has the same leap-second steps as the primary.
* Planet and Moon positions still differ by the two libraries' astronomical models.

## 7. Verification

| Criterion | Evidence |
|---|---|
| 1 same TT within 1 ms | host: both adapters over recording fakes ask for the same TT; device: the backup hook against `ephemerisTimeFor` |
| 2 pre-1972 difference | a committed measurement, recorded in the decision record |
| 3 labels after the table | status tests for both sources |
| 4 boundaries | 1972, every leap step, the validity end and far future, both sources |
| 5 position differences | device test: both libraries, per body, from 1972 at identical TT; before 1972 both with and without the delta T gap |
| 6 fallback | wiring test: either binding asks for the same time |
| 7 ACC-2 | device gate, 60″, against the shared dataset; from 1972 its TT equals the backup's |

Limit of the ACC-2 gate: from 1972 the reference TT comes from the shared conversion, so the gate cannot show an error in that conversion; `horizons_reference_time_test.dart` covers it.

Frozen device figures stay as they are. The retarded-velocity cases call the UT path, so their expected speeds do not change. The speed bounds keep their instants; if a bound is exceeded under the new TT, stop and ask.

Device runs: a physical Android phone, as `com.zodiann.app.devicetest`, one test file at a time. Replacing an installed test app needs the owner's approval.

## 8. Left to the builder

Names of the new native and Dart members; the sample grid for the position differences; where the measurement tool lives; the new decision record `docs/decisions/ZOD-EPH-006-backup-time-scale.md` and the updates to statements that the backup keeps its own delta T (adapter documentation, ZOD-EPH-002 record, the stale "host code never imports" comments); a note on ZOD-TST-005 saying what this task's gate already runs (that task keeps its status and criteria).
