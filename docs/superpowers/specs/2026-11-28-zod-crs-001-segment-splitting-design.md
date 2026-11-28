# ZOD-CRS-001: segment splitting at stationary points (design)

Task: [ZOD-CRS-001](../../development/computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md).
Measurements: [spike note](../../spikes/ZOD-CRS-001-station-scan.md).

## 1. Intent

Cut a UTC range for one body into stretches that move in one direction, and
keep the turning points, so that the crossing solver (ZOD-CRS-002) finds every
crossing, including the three around a retrograde (R-1, CRS-A2, CRS-A4).

**Goals:** an ordered list of one-direction segments; the stationary points,
retrievable; the same stations whatever the step.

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

| | Approach | Trade-off |
|---|---|---|
| 1 | One very fine fixed step (for example one hour for every body) | Simplest; about 800,000 calls for ten years of all bodies but the Moon, and a loop shorter than the step is still missed |
| 2 | **Chosen.** A base step per body that keeps motion under 0.7°, halved where the speed can reach zero | Few calls; needs a measured acceleration bound per body |
| 3 | Estimate the next station from the speed's trend and jump to it | Fewest calls; a poor estimate near a station can skip a loop, and nothing bounds the error |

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
3. Where the end speeds differ in sign, bisect to one second. The station is the
   first sample with the new direction; it closes one segment and opens the
   next.
4. **Reversals under 0.01″ are ignored** (owner decision, 2026-11-28): when two
   consecutive stations differ in longitude by less than CRS-A3's 0.01″, both are
   dropped and the segments around them are joined, without the samples that move
   the other way. The one known case from 1900 to 2100 is Neptune on 1920-08-03
   (0.0066″, behind the Sun, from the library's deflection model). The result
   does not depend on whether a grid sample happens to fall inside it. A range
   that starts or ends inside such a reversal reports the one station it
   contains, because the reversal's size cannot be known from inside the range.

## 5. Output

* `LongitudeSample`: UTC instant, longitude, speed.
* `MotionSegment`: direction and its samples. Neighbouring samples move at most
  0.7° (plus 0.01″ across an ignored reversal), so a consumer can unwrap
  longitude and bracket each whole degree without asking the port again.
  Neighbouring segments share the station sample.
* `StationaryPoint`: UTC instant, longitude, whether the body turns retrograde.
* A sealed result: success (body, segments, stationary points) or failure (the
  port's `EphemerisFailure`).

**What a segment promises:** every sample but a closing station has a speed sign
equal to the segment's direction. It does not promise strictly monotonic
longitude at the finest scale:

* the zero of the speed and the true turning point differ by up to 0.0011″
  (Venus);
* an ignored reversal lies inside its segment;
* at 1972-01-01 TT steps back 46 ms (Moon 0.027″).

## 6. Time-scale steps

No segment boundary is added at 1972-01-01 or at a leap second. A speed sign
does not change there; no jump at any of the 28 instants contains a whole degree
(closest 3.006″); and a solver that brackets between neighbouring samples
converges onto the step instant and stops on time resolution, which the
time-scale decision (section 4) allows. A boundary there would instead leave a
gap that belongs to neither segment.

## 7. Verification

* **Host:** synthetic ports with analytic stations: a triple crossing, a loop
  narrower than the base step, a reversal under and one over 0.01″, wrap at 360,
  range edges, ties, steps, failures. Each rule has a mutation proof.
* **Device (production port):** Mercury, April and May 2023, against station
  times fitted to JPL Horizons longitudes; the Neptune event; the number of
  stations of every body against the hourly scan.
* **Acceptance criterion 1** names the solver, which is ZOD-CRS-002. Here it is
  verified as: three segments, direct, retrograde, direct, each containing the
  degree, so there are exactly three crossings. Their moments are CRS-002's.

## 8. Hand-offs

| Task | Hand-off |
|---|---|
| CRS-002 | Bracket between neighbouring samples; segments share station samples, so count a crossing on a shared sample once; stop on time resolution at time-scale steps; a degree within 0.0011″ of a station is below the segments' resolution; `maxStep` varies the step downward only |
| CRS-003 | The direction is `MotionSegment.retrograde` |
| CRS-004, NFR-001 | The backup library's state is not serialized across isolates (EPH-002 hand-off); a failure from any body must reach the caller |
| EPH-005 | By speed sign, Neptune shows ℞ for 9.5 minutes on 1920-08-03 |
| TST-007 | The oracle needs a tolerance near stations and on 1920-08-03 |
