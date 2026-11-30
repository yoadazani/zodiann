# ZOD-EPH-005 and ZOD-TST-003: retrograde marking and position format

Date: 2026-11-30. Branch: `task/ZOD-EPH-005-ZOD-TST-003-retrograde-position-format`.
Size: small.

## Intent

Every screen that shows a body needs two pure transforms: how the body is moving,
and its sign, degree and minute. Tasks: ZOD-EPH-005 (the transforms) and
ZOD-TST-003 (T-EPH-3).

## Owner decision (2026-11-30)

**ZOD-TST-003 is done in this task.** ZOD-EPH-005 criterion 1 is "T-EPH-3
passes", ZOD-TST-003 writes T-EPH-3, and ZOD-TST-003 depends on ZOD-EPH-005, so
neither could finish first. Both are implemented on one branch and close together.

| Approach | Trade-off | Result |
|---|---|---|
| A. Group ZOD-TST-003 into this task | Slightly bigger; needs the phone before Done | **Chosen** |
| B. ZOD-EPH-005 alone, criterion 1 open | EPH-005 stays unfinished while later tasks depend on it | Rejected |
| C. Move T-EPH-3 out of EPH-005's criteria | Changes an acceptance criterion | Rejected |

## Owner decision (2026-11-30): the real check runs on the phone only

The real Swiss Ephemeris library is built only for Android, so T-EPH-3's
comparison with the published table runs only on a phone. CI runs the classifier
tests and the same judgement against a stand-in port. This departs from the
specification's "Automated tests in the pipeline" (all unit tests run on every
change). The alternative, a committed set of Swiss speeds replayed in CI, was
rejected: it would check numbers recorded earlier from the vendored source, not the
library, the Dart adapter or the phone build as they are at each change.

## Calls made in design

1. **Motion has three states** (`direct`, `retrograde`, `meanRetrograde`), so the
   wheel cannot put ℞ on the node by accident (WH-5). The node is decided by
   `Body.hasConstantMeanRetrograde` before the speed is looked at. Otherwise
   `speed < 0` is retrograde; `0.0` and `-0.0` are direct.
2. **`astro_core` builds the `17°03′` text** (degree unpadded, minute two digits,
   `′` is U+2032, as `kit.js` `fmtDM`). It holds no translatable word, and one
   source serves the readout, the chips and the table.
3. **The minute is the exact floor of the stored number.** In plain floating
   point `(l − ⌊l⌋)·60` can round up to the next whole minute for some longitudes
   under 8° that sit a hair below it. One extra exact check removes this. A
   stored value such as `14 + 32/60` is itself a hair under 14°32′ and shows
   14°31′.
4. **Sign and degree come from the whole degree** (`⌊l⌋ ~/ 30`, `⌊l⌋ % 30`),
   equal to the specification's formulas and to the ZOD-L10-007 note, in integer
   arithmetic. The input is normalized with `normalizeDegrees`.
5. **Published source:** SkyEye by Obliquity (L. M. Stockman and D. Harper),
   computed from JPL DE406, which is not the app's ephemeris or code. Only its
   "stationary in ecliptic longitude" lines are used; its right-ascension stations
   are separate events, on the same day or up to two days away. Windows: Venus 2023-07-23 to 2023-09-04, Mercury
   2023-04-21 to 2023-05-15 and 2023-08-23 to 2023-09-15.
6. **The station days are not asserted.** The pages give no time of day or time
   zone. Each day is sampled at 12:00 UTC from 30 days before a retrograde station
   to 30 days after the direct one, leaving out the two station days.
7. **The judgement is shared test code**, run on the host against a stand-in port
   (so a broken classifier fails in CI) and on the phone against the Swiss
   Ephemeris adapter. The real library runs only on a device.

## Not in scope

Drawing ℞ and degree labels, the readout and the tables (ZOD-WHL-004, 006, 009,
018, 021, ZOD-XLS-013); aspects (ZOD-ASP-001); the crossing code's own
`retrograde` flags, which stay as they are.

## Limits

CI does not run the real-ephemeris check. Station days are checked to one day, not
to a time. iOS is not verified.
