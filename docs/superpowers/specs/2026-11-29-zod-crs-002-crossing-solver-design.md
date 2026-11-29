# ZOD-CRS-002: per-segment crossing solver (design)

Task: [ZOD-CRS-002](../../development/computation-engine/ZOD-CRS-002-implement-the-per-segment-crossing-solver-bisection-brent-newton.md).
Builds on: [ZOD-CRS-001 design](2026-11-28-zod-crs-001-segment-splitting-design.md).

## 1. Intent

Given the segments of one body (ZOD-CRS-001), find the moment its longitude
reaches each whole degree: none missing, none invented, in time order, accurate
to CRS-A3.

**Goals:** every crossing exactly once; a closed bracket at every iteration;
0.01″ and 1 second; any moment that cannot meet that is marked as such.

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
5. Accuracy takes priority over performance estimates: no iteration cap returns a
   result that has not met the stop rule, and the call counts below are
   estimates, not requirements.

**Also decided (owner, 2026-11-29):** a moment needs 0.01″ **and** 1 second;
corrections use the ephemeris speed; rounding to the second happens only on
screen and in export.

## 2. Constraints

* Pure Dart in `astro_core` (ARCH-2); synchronous, no mutable global state, the
  `EphemerisPort` passed in (ARCH-1). The port must be the one that produced the
  split.
* Only `position()` is called (the node-bypass guard).
* A port failure is returned; no partial result (R-2).
* Longitudes are compared with `signedDegreesBetween`, never by subtraction.

## 3. Approaches

| | Approach | Trade-off (calls per crossing are estimates) |
|---|---|---|
| A | **Chosen (owner decision, 2026-11-29).** Linear estimate, up to 3 corrections inside a bracket, halving when a correction is unsafe | About 4 calls; uses the specification's correction formula |
| B | Brent's method | About 6; needs no speed; more intricate |
| C | Halving only | About 18; simplest; ignores the formula |

## 4. Which crossings exist

Each segment moves one way over less than a circle. Its samples are unwrapped
(own longitude plus whole turns), and the solver walks them keeping the next
whole degree not yet reached **in the segment's direction**.

* Degree `d` belongs to the neighbouring pair `(a, b)` with `a ≤ d < b` in that
  direction. `b` is included only for the last sample of the range. A
  single-sample last segment on a whole degree owns it.
* A degree is taken once. A later sample that moves back (the 1972 time step, an
  ignored reversal, the turning-point limit) never produces it again and never
  produces it in the opposite direction.
* The reported degree is the value reached, modulo 360: backward through 0°
  reports 0, never 359 or 360.
* A shared boundary sample on a whole degree belongs to the later segment.

### Turning points on a whole degree

A stationary point is **on** degree `d` when its longitude is within **0.0011″**
of `d`: the largest measured gap between the zero of the speed and the true
turning point (ZOD-CRS-001 spike, section 1). Inside it the body may reach `d`
no times, once or twice, and the solver cannot know which.

* Exactly **one** crossing is reported: at the stationary instant, owned by the
  later segment, marked `turningPoint`. Neither neighbouring segment reports
  that visit again.
* Consecutive stationary points on the same visit (a tiny reversal on the degree)
  still give one, at the last of them.
* A degree farther than 0.0011″ follows the ordinary rules: not reached, or once
  in each segment that passes it.

**Named exception:** inside the 0.0011″ band one crossing is reported, whatever
the true count. No station from 1900 to 2100 (primary source) is within 1.17″ of
a whole degree, so this changes no known result. The backup source was not
measured.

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
5. After the corrections, halving continues until done.

**Done (`converged`):** a point within 0.01″ of `d`, inside a bracket no longer
than 1 second. A longitude exactly equal to `d` is done at once.

**Done (`discontinuity`):** the bracket reaches 1 µs and no usable point is within
0.01″. The longitude jumps over `d`. The lower end is returned, marked. A
continuous longitude cannot end here.

**The returned instant** lies in `[a, b)`. `b` is returned only when it is the
last sample of the range and exactly on the degree.

0.01″ alone is not enough: for slow bodies and near turning points the time could
be off by seconds or minutes, so both conditions apply.

## 6. Time-scale discontinuities

| Case | Result |
|---|---|
| Leap second: longitude jumps forward past `d` | One crossing, `discontinuity`, within 1 µs before the jump; never dropped, never passed off as 0.01″ |
| Leap second, no degree in the jump | Nothing special |
| 1972-01-01: longitude steps back 46 ms and repeats a stretch holding `d` | One crossing, `converged`, at one of the two instants (under 1 s apart); no backward or second crossing |
| A range that starts or ends inside those 46 ms | The crossing may fall outside the range, as its other instant does |

No jump from 1900 to 2100 holds a whole degree with the primary source (ZOD-CRS-001
design section 7), so these rules are proved on synthetic ports.

## 7. Output

* `CrossingMoment`: UTC instant (full precision, not rounded), degree 0 to 359,
  longitude at that instant, owning `MotionSegment`, and kind:

| Kind | Longitude within | Instant accurate to |
|---|---|---|
| `converged` | 0.01″ | 1 s |
| `turningPoint` | 0.0011″ | the stationary instant (1 s). At a touch the longitude is flat, and instants minutes apart meet the degree equally well |
| `discontinuity` | the size of the jump (Moon up to about 0.55″) | 1 s |

* A sealed result: success (body, moments in time order) or failure (the port's
  `EphemerisFailure`). Instants never decrease. Two degrees can share an instant
  only when one jump holds both, which needs a jump far larger than any real one;
  they are then ordered in the direction of motion.
* One entry point takes the port, a `SegmentSplitSuccess` and an optional set of
  degrees (all when absent). A degree outside 0 to 359 is an `ArgumentError`.
* Derived, never persisted. It does not replace `Crossing`, which CRS-003 builds.

## 8. Verification

* **Host, synthetic ports with analytic answers.** Each crossing within 0.01″ and
  1 s of the analytic root; counts against an independent walk
  (`expectEveryCrossingOnce` style); time order, a shared instant included;
  triple crossing;
  every ownership edge (sample, station, revolution cut, range start and end,
  single-sample segment, an instant just before a boundary); 0° forward and
  backward; turning points exact, just inside and just outside 0.0011″, doubled,
  and across 0°; forward and backward time jumps with and without a degree;
  speeds that are zero, wrong in sign or wrong in size (halving still
  converges); several `maxStep` values; degree filter; port failure. Each rule has
  a mutation proof. Port calls per crossing are counted.
* **Device (production port).** Mercury, April and May 2023, degree 40: three
  moments, direct, retrograde, direct, each inside the minute found by the
  ZOD-CRS-001 one-minute scan, which is independent of the solver but uses the
  same library (10 April, 4 May, 25 May), each within 0.01″. This closes
  ZOD-CRS-001 criterion 1 and that task. All bodies over sampled periods: every
  moment within 0.01″. Around 1972-01-01 and a leap second: only `converged`.

Task criteria: T-CRS-1 is the 0.01″ check (discontinuities are its named
exception, none with the primary source); T-CRS-3 is the 0° tests; convergence
independent of the splitting step is the `maxStep` tests.

## 9. Departures from the task text (owner decisions, 2026-11-29)

| Text | Decided | Why |
|---|---|---|
| `v` measured over one minute ("Degree crossings", task details) | The ephemeris speed | CRS-A1, in the accuracy section that overrides other computation rules; no extra calls |
| "Display the resulting moment to the second" (CRS-A5) | The core keeps full precision; screen and export round | Rounding in the core could move the Moon about 0.27″, past CRS-A3 |

The task file gets a note for both; the owner edits the specification.

## 10. Hand-offs

| Task | Hand-off |
|---|---|
| CRS-003 | Mark from `segment.retrograde`. A `turningPoint` is owned by the segment after the turn; CRS-003 defines its mark |
| CRS-004 | Pass sign and degree filters as the degree set; merge bodies by time; keep the kind |
| WHL-021, XLS-013 | Round to the second for display; decide whether `turningPoint` and `discontinuity` are shown differently |
| TST-007 | A touch counts once; near a turning point and at a time jump the oracle needs its own tolerance |
| TST-008 | T-CRS-1 tolerance by kind (section 7) |
| NFR-004 | Port calls per crossing, measured |
