# ZOD-CRS-002: per-segment crossing solver (design)

Task: [ZOD-CRS-002](../../development/computation-engine/ZOD-CRS-002-implement-the-per-segment-crossing-solver-bisection-brent-newton.md).
Builds on: [ZOD-CRS-001 design](2026-11-28-zod-crs-001-segment-splitting-design.md).

## 1. Intent

Given the segments of one body (ZOD-CRS-001), find every moment its longitude
reaches a whole degree, in time order and accurate to CRS-A3, and say plainly
when that cannot be done.

**Non-goals:** the retrograde mark (CRS-003); range and row limits, several
bodies, merging (CRS-004); the dense-scan oracle (TST-007); rounding for display
(WHL-021, XLS-013); isolate wiring (NFR-001).

**Requirements (owner decisions, 2026-11-29):**

1. Every solve keeps a valid bracket, and halving takes over when a correction is
   unsafe.
2. A turning point exactly on a whole degree counts once, never twice.
3. A time-scale discontinuity never produces a silent false or missing crossing.
4. Chronological order, boundary ownership and the 0° crossing meaning are
   preserved.
5. Accuracy takes priority over performance estimates.
6. No tolerance can create a crossing.
7. Real crossings and discontinuity events are distinct results.
8. Failing to converge has explicit failure behaviour.
9. Phone testing loses no data.

**Also decided (owner, 2026-11-29):** a moment needs 0.01″ **and** 1 second;
corrections use the ephemeris speed; rounding to the second happens only on
screen and in export.

## 2. Constraints

* Pure Dart in `astro_core` (ARCH-2); synchronous, no mutable global state, the
  `EphemerisPort` passed in (ARCH-1). The port must be the one that produced the
  split.
* Only `position()` is called (the node-bypass guard).
* The leap-second table is the one the port converts time with
  (`LeapSecondTable.bundled` unless another is passed).
* "Accurate" means relative to the longitude the port returns.

## 3. Approaches

| | Approach | Trade-off (calls per crossing are estimates) |
|---|---|---|
| A | **Chosen (owner decision, 2026-11-29).** Linear estimate, up to 3 corrections inside a bracket, halving when a correction is unsafe | About 4 calls; uses the specification's correction formula |
| B | Brent's method | About 6; needs no speed; more intricate |
| C | Halving only | About 18; simplest; ignores the formula |

## 4. When a crossing exists

**Evidence rule.** A crossing of degree `d` is reported only when longitudes the
port returned show `d` reached: one before it and one past it, or one exactly
equal to it. "Before", "past" and "equal" are plain comparisons with **no
margin** (the wrap at 0° is handled without rounding, so `signedDegreesBetween`
is not used for this test). Closeness to a degree never creates a crossing.

The design uses two other small numbers, and neither can create one:

| Number | Only decides |
|---|---|
| 0.01″ and 1 s | when the search for an **already bracketed** crossing may stop |
| 1″ around a stationary point | where to look more closely (below) |

**Walking a segment.** Each segment moves one way over less than a circle. Its
samples are unwrapped (own longitude plus whole turns), and the solver keeps the
next whole degree not yet reached **in the segment's direction**.

* Degree `d` belongs to the neighbouring pair `(a, b)` with `a ≤ d < b` in that
  direction. `b` is included only for the last sample of the range. A
  single-sample last segment exactly on a degree owns it.
* A degree is taken once. A later sample that moves back (the 1972 time step, an
  ignored reversal) never produces it again, in either direction.
* The reported degree is the value reached, modulo 360: backward through 0°
  reports 0, never 359 or 360.
* A shared boundary sample exactly on a degree belongs to the later segment.

### Turning points near a whole degree

The splitter's stationary point is where the **speed** is zero. The longitude can
turn up to 0.0011″ beyond it (ZOD-CRS-001 spike, section 1), minutes away, so the
stationary sample alone cannot say whether a nearby degree is reached.

Where a whole degree lies within 1″ of a stationary point's longitude, the solver
finds the true turning point from the longitude itself:

* **Window:** on each side of the stationary point, outward to whichever comes
  first: the first sample more than 1″ from its longitude (a revolution cut does
  not stop the walk), a range end, or halfway in time to a neighbouring stationary
  point.
* **Search:** the highest longitude in the window (lowest when the body turns
  direct), narrowing the window to 1 µs. The result is the turning point `E`.
* **Use:** for crossings, `E` replaces the stationary point as the place where one
  segment ends and the next begins.
* **Failure:** if the extreme value is only at a window edge that is not a range
  end, no turning point was found (section 7).

The ordinary rules then give the count, with no tolerance:

| True turning point | Crossings of `d` |
|---|---|
| short of `d`, by any amount | none |
| exactly `d` | one, at `E`, owned by the later segment |
| past `d` | two, one on each side |
| past `d`, but the two moments less than 1 s apart | one, at `E`: they cannot be told apart at the required accuracy |

The search assumes one turning point in the window. No station from 1900 to 2100
(primary source) is within 1.17″ of a whole degree, so this search is not
expected to run on real data there; synthetic ports prove it. The backup source
was not measured.

## 5. Finding the moment

The bracket is the pair `(a, b)`: the longitude is before `d` at the lower end and
past it at the upper end. Every evaluation is strictly inside and replaces one
end, so the bracket stays valid.

1. First point: linear interpolation between `a` and `b`; the middle if that is
   not strictly inside.
2. Up to three corrections `t ← t − (l(t) − d) ÷ v`, with `v` the **ephemeris
   speed** at `t` (CRS-A1).
3. A correction is unsafe when `v` is zero or against the segment's direction,
   when the new point is not strictly inside the bracket, or when the previous
   correction did not at least halve the deviation. Then the bracket is halved.
4. Once a point is within 0.01″ and the bracket is wider than 1 second, the point
   0.5 s toward the other side is evaluated, to close the bracket. If that point
   is not strictly inside the bracket, the bracket is halved instead.
5. After the corrections, halving continues until the search ends.

**It ends in exactly one of three ways:**

1. **Crossing:** a longitude exactly equal to `d`; or a point within 0.01″ inside
   a bracket no longer than 1 second.
2. **Jump:** the bracket reaches 1 µs with no usable point within 0.01″, and the
   jump is a known one (section 6).
3. **Failure:** the bracket reaches 1 µs the same way and the jump is not a known
   one (section 7).

0.01″ alone is not enough: for slow bodies and near turning points the time could
be off by seconds or minutes, so both conditions apply. The returned instant lies
in `[a, b)`; `b` is returned only when it is the last sample of the range and
exactly on the degree.

## 6. Real crossings and discontinuity events

| Result | Meaning | Guarantee |
|---|---|---|
| `DegreeCrossing` | The longitude reaches `d` at a representable instant | within 0.01″; instant within 1 s |
| `DegreeJump` | The longitude passes `d` between two instants 1 µs apart, at a leap second. No UTC instant has it at `d`: it happened inside the inserted second | the two instants and their longitudes; **no** 0.01″ claim (Moon up to about 0.55″ apart) |

They are two types of one sealed `CrossingEvent`, so every consumer must handle
both and cannot read a jump as a crossing.

A jump is **known** only when both hold:

* a step of the leap-second table that **raises** TAI − UTC lies after the lower
  instant and no later than the upper one;
* the longitudes differ by no more than 1.5 times the motion of one second at the
  larger of the two speeds.

| Case | Result |
|---|---|
| Leap second, `d` inside the jump | One `DegreeJump` |
| Leap second, no degree inside | Nothing special |
| 1972-01-01: time steps back 46 ms and repeats a stretch holding `d` (a negative leap second would behave the same way, over 1 s) | One `DegreeCrossing`, at one of its two instants; no backward or second one |
| A range that starts or ends inside such a repeat | The crossing may fall outside the range, as its other instant does |
| Any other jump over `d`, or one too large for its leap second | Failure |

No jump from 1900 to 2100 holds a whole degree with the primary source
(ZOD-CRS-001 design section 7), so these rules are proved on synthetic ports.

## 7. Failure behaviour

The result is sealed:

| Result | When | Carries |
|---|---|---|
| Success | every requested crossing resolved | body, events in time order |
| Ephemeris failure | the port failed for any instant (R-2) | the port's `EphemerisFailure` |
| Not resolved: unexplained jump | section 5, ending 3 | body, degree, both instants and longitudes |
| Not resolved: no turning point | the section 4 search failed | body, degree, the window's instants and longitudes |

* **All or nothing.** A failure returns no events, from the first problem met. A
  table with a row missing would be wrong data shown as complete.
* **No weaker answer.** There is no iteration cap and no fallback to a result
  that has not met section 5. Every search shrinks a whole number of
  microseconds, so it always ends, in one of the three ways.
* A degree outside 0 to 359 is an `ArgumentError`.
* On the backup source, which converts time its own way, a small step there that
  holds a degree would end in "unexplained jump". Not measured.

**Omissions that remain**, inherited from the splitter (ZOD-CRS-001): crossings
inside a reversal its sampling cannot detect (shorter than 1 minute, or faster
than the body's bound), and inside an ignored reversal whose longitude turns past
a degree only within the 0.0011″ gap. Neither can create a false crossing.

## 8. Output

* `DegreeCrossing`: degree 0 to 359, UTC instant (full precision, not rounded),
  longitude there, owning `MotionSegment`, and whether it is at a turning point.
* `DegreeJump`: degree, the two UTC instants and longitudes, owning segment.
* Events are ordered by instant (a jump by its earlier one). Instants never
  decrease; two degrees can share one only when a single jump or range edge holds
  both, and then follow the direction of motion.
* One entry point takes the port, a `SegmentSplitSuccess`, an optional set of
  degrees (all when absent) and an optional leap-second table.
* Derived, never persisted. It does not replace `Crossing`, which CRS-003 builds.

## 9. Verification

**Host, synthetic ports with analytic answers.**

* Each crossing within 0.01″ and 1 s of the analytic root; counts against an
  independent walk; time order; triple crossing.
* Every ownership edge: sample, station, revolution cut, range start and end,
  single-sample segment, an instant just before a boundary; 0° forward and
  backward.
* **No false crossing:** a turning point short of a degree by amounts from 1e-12°
  to 1″ gives none; the same over it gives two, or one under 1 s apart; exact
  gives one. With the speed zero placed minutes before and after the true turning
  point, doubled turning points, and across 0°.
* Jumps: forward and backward, with and without a degree, at a leap second, away
  from one, and too large for one.
* Failures: each result of section 7, with no events returned.
* Speeds that are zero, wrong in sign or in size (halving still converges);
  several `maxStep` values; degree filter. Each rule has a mutation proof. Port
  calls per crossing are counted.

**Device (production port).** Mercury, April and May 2023, degree 40: three
moments, direct, retrograde, direct, each inside the minute found by the
ZOD-CRS-001 one-minute scan, which is independent of the solver but uses the same
library (10 April, 4 May, 25 May), each within 0.01″. This closes ZOD-CRS-001
criterion 1 and that task. All bodies over sampled periods: every event a
`DegreeCrossing` within 0.01″. Around 1972-01-01 and a leap second: no jump and
no failure.

Task criteria: T-CRS-1 is the 0.01″ check on every `DegreeCrossing` (a
`DegreeJump` is not a crossing moment; the primary source has none from 1900 to
2100); T-CRS-3 is the 0° tests; convergence independent of the splitting step is
the `maxStep` tests.

### Phone testing: no data loss

From the pinned Flutter tool's source: a device test run removes the app
afterwards unless told not to, and if installing over an installed app fails, it
uninstalls that app and tries again. So:

1. Before every run, a read-only check, for each user on the device, that
   `com.zodiann.app` is absent, including a removed app whose data was kept
   (`adb -s <device id> shell pm list packages -u`, exact name).
2. If it is present in any form, **nothing is run**. The owner decides what
   happens next. A build left by an earlier test run counts too.
3. If it is absent, the run uses `--no-uninstall`.
4. No `adb uninstall`, `pm clear` or other removal. The test build stays on the
   phone until the owner asks for it to be removed.
5. If the test cannot be run under these rules, device verification stays
   outstanding, and ZOD-CRS-001 criterion 1 stays open.

## 10. Departures from the task text (owner decisions, 2026-11-29)

| Text | Decided | Why |
|---|---|---|
| `v` measured over one minute ("Degree crossings", task details) | The ephemeris speed | CRS-A1, in the accuracy section that overrides other computation rules; no extra calls |
| "Display the resulting moment to the second" (CRS-A5) | The core keeps full precision; screen and export round | Rounding in the core could move the Moon about 0.27″, past CRS-A3 |

The task file gets a note for both; the owner edits the specification.

## 11. Hand-offs

| Task | Hand-off |
|---|---|
| CRS-003 | Mark from `segment.retrograde`. A turning-point crossing is owned by the segment after the turn; CRS-003 defines its mark, and a jump's |
| CRS-004 | Pass sign and degree filters as the degree set; merge bodies by time; handle both event types and surface both failure kinds, never as an empty table |
| WHL-021, XLS-013 | Round to the second for display; decide how a jump and a turning-point crossing are shown |
| EPH-007 | The solver and the adapter receive the same leap-second table |
| TST-007 | A touch counts once; near a turning point and at a time jump the oracle needs its own tolerance |
| TST-008 | T-CRS-1 applies to `DegreeCrossing` |
| NFR-004 | Port calls per crossing, measured |
