# ZOD-CRS-001: segment splitting (design)

Task: [ZOD-CRS-001](../../development/computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md).
Measurements: [spike note](../../spikes/ZOD-CRS-001-station-scan.md).

## 1. Intent

Cut a UTC range for one body into stretches that move in one direction and cross
each whole degree at most once, and keep the turning points, so that the
crossing solver (ZOD-CRS-002) finds every crossing, including the three around a
retrograde (R-1, CRS-A2, CRS-A4).

**Goals:** an ordered list of segments, each with at most one crossing of any
whole zodiac degree; the stationary points, retrievable; no crossing duplicated
or lost between segments; the same stations whatever the step, for every
reversal the sampling detects (section 6).

**Non-goals:** finding crossing moments (CRS-002), the retrograde mark on a
crossing (CRS-003), the range and row limits (CRS-004), isolate wiring
(NFR-001), the dense-scan oracle (TST-007), a retrograde API (EPH-005).

## 2. Constraints

* Pure Dart in `astro_core` (ARCH-2); synchronous, no mutable global state, the
  `EphemerisPort` passed in (ARCH-1).
* Only `position()` is called, the node included (the node-bypass guard).
* The speed comes from the ephemeris; negative means retrograde (CRS-A1). Zero
  and -0.0 are direct.
* A port failure is returned, never skipped or approximated (R-2).
* The supported range stays where it is (`SupportedRangeEphemeris`).

## 3. Approaches

**Finding the turning points**

| | Approach | Trade-off |
|---|---|---|
| 1 | One very fine fixed step (for example one hour for every body) | Simplest; about 800,000 calls for ten years of all bodies but the Moon, and a loop shorter than the step is still missed |
| 2 | **Chosen.** A base step per body that keeps motion under 0.7°, halved where the speed can reach zero | Few calls; needs a measured acceleration bound per body |
| 3 | Estimate the next station from the speed's trend and jump to it | Fewest calls; a poor estimate near a station can skip a loop, and nothing bounds the error |

**One crossing per segment (CRS-A2).** Turning points alone do not give it: the
Sun, the Moon and the node never turn, and Venus and Mars move forward for more
than a full circle.

| | Approach | Trade-off |
|---|---|---|
| A | Split at turning points only; "one crossing" holds between neighbouring samples | No extra boundaries; CRS-A2's sentence does not hold for a segment |
| B | **Chosen (owner decision, 2026-11-28).** Also end a segment at each completed 360°, as a distinct boundary type | CRS-A2 holds for every segment; a few more boundaries and port calls |

**Reversals below the solver's precision (CRS-A3, 0.01″).**

| | Approach | Trade-off |
|---|---|---|
| A | Ignore every one, and name it as an exception to CRS-A2 | Simplest; a segment can cross a degree three times |
| B | **Chosen (owner decision, 2026-11-28).** Ignore one only when no whole degree lies in it | CRS-A2 holds across every detected reversal, for one comparison; where it holds a degree, finding it still depends on the sampling |
| C | Remove every resolution limit: stations at the longitude extremum and a boundary at the 1972 step | A larger redesign, and the sampling limit remains |

## 4. Algorithm

1. Walk the range on a grid of the body's base step; the last sample is the range
   end.

   | Body | Base step | Near-station acceleration bound (deg/day²) |
   |---|---|---|
   | Moon | 1 h | 0 (never stationary) |
   | Mercury | 6 h | 0.3 |
   | Venus | 12 h | 0.065 |
   | Sun | 12 h | 0 (never stationary) |
   | Mars | 12 h | 0.023 |
   | Jupiter | 1 day | 0.0055 |
   | Saturn | 1 day | 0.003 |
   | Uranus | 1 day | 0.0015 |
   | Neptune, Pluto | 1 day | 0.001 |
   | Node | 1 day | 0 (constant speed) |

   The bounds are about 1.5 times the measured near-zero accelerations.
2. Halve an interval, down to one minute, when the longitude moved more than
   0.7°, or when `|v0| + |v1| <= bound * length`. The second rule holds for every
   interval that contains a zero of a speed whose acceleration is within the
   bound, so two sign changes cannot hide in a longer interval.
3. **Stationary boundary.** Where the end speeds differ in sign, bisect to one
   second. The station is the first sample with the new direction; it closes one
   segment and opens the next.
4. **A small reversal with no whole degree in it is ignored** (owner decisions,
   2026-11-28). Between the station that opened the current segment and the next
   one, if the body travelled under CRS-A3's 0.01″ (the segment's unwrapped
   travel, not the difference of the two longitudes, which is as small for an
   almost complete circle) **and** no whole degree lies between the two station
   longitudes (both ends included), both are dropped and the segments around them
   are joined, without the samples that move the other way. Dropping such a pair
   cannot change how often any degree is crossed (within the turning-point limit
   of section 6). If a degree lies in it, both
   stations are kept, and each of the three segments crosses that degree at most
   once (once each when it lies strictly between the two stations). A
   revolution boundary is never dropped and never counts as the first of such a
   pair. The one known case from 1900 to 2100 is Neptune on 1920-08-03 (0.0066″,
   behind the Sun, from the library's deflection model); it holds no whole degree,
   so the result is the same whether or not a grid sample falls inside it. A
   range that starts or ends inside a reversal reports the one station it
   contains, because the reversal's size cannot be known from inside the range.
5. **Full-revolution boundary.** The unwrapped longitude is followed from each
   segment's start. When the segment has travelled more than three quarters of a
   circle and the next sample reaches or passes the segment's start longitude, the interval is
   bisected to one second, and the boundary is the **last instant before** the
   body returns to that longitude. So a segment's travel is always **less than**
   360° (short of it by at most one second of motion: 0.65″ for the Moon). The
   next segment starts at the boundary and counts its own revolution. The test is
   made on the start longitude itself, so no rounding accumulates. A revolution
   completed between a sample and a station is cut before the station.

## 5. Output

* `LongitudeSample`: UTC instant, longitude, speed.
* `SegmentBoundary` (sealed): UTC instant and longitude, with two kinds:
  * `StationaryBoundary`: a significant direction reversal; also tells whether
    the body turns retrograde. These are the stored stationary points (CRS-A4).
  * `FullRevolutionBoundary`: a completed 360° of unwrapped longitude. It is not
    a stationary point, and the direction does not change.
* `MotionSegment`: direction, samples, and the boundary that closes it (none for
  the last segment, which ends at the range end). Neighbouring samples move at
  most 0.7° (plus 0.01″ across an ignored reversal), so a consumer can unwrap
  longitude and bracket each whole degree without asking the port again.
  Neighbouring segments share the boundary sample.
* A sealed result: success (body, segments in time order; the boundaries and the
  stationary points are read from them) or failure (the port's
  `EphemerisFailure`).

## 6. One crossing per segment, and who owns a shared boundary

* A segment moves in one direction over less than 360°, so it reaches each
  longitude at most once: **at most one crossing of any whole degree** (CRS-A2).
  A segment holding an ignored reversal (step 4) passes the longitudes inside it
  more than once; by that rule none is a whole degree.
* A segment owns the instants from its start up to, **not including**, its
  closing boundary; the last segment also owns the range end
  (`MotionSegment.owns`). Every instant of the range has exactly one owner, so a
  crossing on a shared boundary belongs to the later segment only: none is
  duplicated or lost.

**Resolution limits.** Two effects are finer than what the splitter resolves;
inside them the ephemeris passes a longitude more than once within one segment.
Acceptance criterion 4 names both, and the sampling limit below, as its only
exceptions:

| Effect | Width | Nearest whole degree, primary source, 1900 to 2100 |
|---|---|---|
| Zero of the speed against the true turning point | up to 0.0011″ | 1.18″ (Mercury, 1923-01-20) |
| TT stepping back 46 ms at 1972-01-01 | Moon 0.027″ | 176″ |

Neither contains a whole degree, so these two limits break the property for no
segment of the primary source over the supported range (the sampling limit is
below); the device test checks both against the
production port. The backup source was not measured.

**Sampling.** Like any sampled method, the split sees only reversals the sampling
detects. Step 2 finds every pair of sign changes longer than a minute while the
speed's rate of change stays within the body's bound. A reversal shorter than
1 minute, or shorter than the body's base step with a speed changing faster than
the bound, can be missed; if it held a whole degree, one segment would cross
that degree three times. The sampled scans from 1900 to 2100
found one reversal outside it, Neptune's, which holds none.

## 7. Time-scale steps

No segment boundary is added at 1972-01-01 or at a leap second. A speed sign
does not change there; no jump at any of the 28 instants contains a whole degree
(closest 3.006″); and a solver that brackets between neighbouring samples
converges onto the step instant and stops on time resolution, which the
time-scale decision (section 4) allows.

## 8. Verification

* **Host:** synthetic ports with analytic stations: a triple crossing; a loop
  narrower than the base step; reversals under and over 0.01″, with and without a whole degree in them,
  across 0° too; the Moon, the Sun,
  the node and a retrograde body over several revolutions; loops longer than a
  revolution; a station just before, just after and within 0.01″ of a completed
  revolution; an ignored reversal around a revolution; wrap at 360; range edges;
  ties; steps; failures. Every success is checked for the segment invariants, and
  crossing counts are compared with a dense walk of the analytic longitude: at
  most one per degree per segment, and none missing or repeated overall. Each
  rule has a mutation proof.
* **Device (production port):** Mercury, April and May 2023, against station
  times fitted to JPL Horizons longitudes; the Neptune event; station and
  revolution counts of every body against the host scan; the resolution-limit
  margins.
* **Acceptance criterion 1** names the solver, which is ZOD-CRS-002, and stays
  open until that task finds the moments. Here: three segments, direct,
  retrograde, direct, each containing the degree, so there are exactly three
  crossings.

## 9. Hand-offs

| Task | Hand-off |
|---|---|
| CRS-002 | Closes acceptance criterion 1: add the three-moments test, tick the criterion in the ZOD-CRS-001 task file, then set that task to Done (task file, `TASKS.md`, PROGRESS). Each segment has at most one crossing per whole degree; solve within the segment. The samples decide which segment holds a crossing: a degree belongs to the neighbouring pair that brackets it, the later sample's longitude excluded (included only at the range end). Keep the converged instant inside that bracket and before the closing boundary's instant, so a result within tolerance of a boundary is never returned as the boundary instant and then dropped; `owns` answers for exact instants only. A single-sample last segment is possible, and if its longitude is a whole degree the crossing is its own; stop on time resolution at time-scale steps; `maxStep` varies the step downward only |
| CRS-003 | The direction is `MotionSegment.retrograde` (direction of motion; the node's displayed mean ℞ stays with `Body.hasConstantMeanRetrograde`) |
| CRS-004, NFR-001 | The backup library's state is not serialized across isolates (EPH-002 hand-off); a failure from any body must reach the caller |
| EPH-005 | By speed sign, Neptune shows ℞ for 9.5 minutes on 1920-08-03; EPH-005 defines no speed rule that conflicts with `speed < 0` |
| TST-007 | The oracle needs a tolerance near stations and on 1920-08-03; a revolution boundary is not a station |
