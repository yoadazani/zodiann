# ZOD-TST-007: the dense-scan crossing comparison (design)

Task: [ZOD-TST-007](../../development/testing-qa/ZOD-TST-007-author-the-dense-scan-crossing-completeness-oracle-t-crs-2-acc-4.md).
Builds on the [ZOD-CRS-002](2026-11-29-zod-crs-002-crossing-solver-design.md),
[ZOD-CRS-003](2026-11-29-zod-crs-003-retrograde-mark-design.md) and
[ZOD-CRS-004](2026-11-29-zod-crs-004-crossing-query-design.md) designs.

## 1. Intent

Show, on the ephemeris the app ships, that the degree-crossing query reports
every crossing and no other (T-CRS-2, ACC-4, R-1): a naive fixed-step scan in
test code, compared with `queryCrossings`. A pass closes ZOD-CRS-003 criterion 2
and ZOD-CRS-004 criterion 4.

**Non-goals:** changing production code; speed (ZOD-NFR-004); the 0.01″
precision test (ZOD-TST-008); the backup source and iOS; release gating
(ZOD-TST-017).

**Anti-goals:** the scan reachable from production code; a pass that compared
nothing; a difference removed by loosening the comparison; a scan that shares
crossing logic with the solver.

## 2. Constraints

* Test code only. No new dependency.
* The port is the production one,
  `SupportedRangeEphemeris(SwissEphemeris(source: NativeSwissCalculationSource(...)))`.
  Its native library is built for Android only, so the real comparison runs on a
  physical phone.
* The scan and the comparison are independent of the code they check: they use
  the port, `Body`, the range constants and plain arithmetic. No splitter,
  solver, turn positions, angle helpers or sampling steps from `astro_core`.
* Phone testing follows the no-data-loss rules (ZOD-CRS-002 design, section 9).

## 3. Approaches

| | Approach | Trade-off |
|---|---|---|
| 1 | **Chosen.** The scan runs inside the phone test and is compared there with the query | Checks the shipped build with the least new code; needs the phone; cannot block a pull request |
| 2 | A C program on the computer writes the expected crossings; the phone compares | Reusable reference, but a very large file (the Moon has nearly a million crossings) and a second copy of the time conversion; the specification says the scan runs in the test |
| 3 | The library built for the computer; scan and query both there | No phone, and a short window could run in CI; new loading code, and not the build the app ships |

How much of 1900 to 2100 (times are estimates):

| | Coverage | Phone time | Trade-off |
|---|---|---|---|
| A | **Chosen.** All of it at 10 minutes, and mid-2022 to end-2023 at 1 minute | about 20 min | Full coverage; times held to 10 minutes, to 1 minute in the window |
| B | All of it at 1 minute | about 3 hours | Tighter times everywhere; awkward to rerun |
| C | Only the window, at 1 minute | about 2 min | Says nothing about the other years |

## 4. Behaviour

### The scan

For one body, positions at a fixed step from the first instant of a range to the
last, which is always sampled. Every whole degree the longitude reaches between
two neighbouring samples, across 0° included, is one expected crossing: its
degree, the two instants, and its mark (retrograde when the longitude went
down). It never bisects, refines or reads the speed.

It fails instead of guessing:

* a sample exactly on a whole degree (it could be a touch);
* a turn (neighbouring steps in opposite directions) whose extreme sample is
  within 0.05″ short of the next whole degree: a pair of crossings could hide
  between the samples. A turn can overshoot its samples by at most
  `a·h²/8`; at 10 minutes and the largest acceleration measured, 0.9°/day²
  ([station scan](../../spikes/ZOD-CRS-001-station-scan.md), section 1), that is
  0.02″. The closest station to a whole degree from 1900 to 2100 is 1.18″
  (section 8), so a correct run should never meet this.

### The query

`queryCrossings` for one body, no filters, all rows. A range longer than
`CrossingQuery.maxSpan` is asked in consecutive pieces, each starting at the
previous one's end instant; a row repeated on that shared instant (same body,
degree and instant) is removed. A rejection or a failure fails the test, as does
a total that differs from the row count.

### The comparison

Per body, in time order: the same number of crossings, and for each pair the same
degree, the same retrograde mark, and a query time inside the scan's two instants
widened by 1 second. A failure names the body and the first difference, with both
sides.

### Coverage

| Pass | Range | Step | Bodies |
|---|---|---|---|
| Whole | `SupportedDateRange` | 10 minutes | all eleven: the ten of ACC-4 and the node |
| Fine | 2022-07-01 00:00 to 2024-01-01 00:00 UTC | 1 minute | all eleven |

Checks that the run compared what it claims, on the fine pass:

* every body has crossings;
* Mercury to Pluto each have retrograde ones, the Sun and the Moon none, and
  every one of the node's is retrograde;
* Mercury at 40°, April and May 2023, is crossed three times (forward,
  retrograde, forward).

### On the computer and in CI

With made-up motion, tests show that the scan finds a retrograde loop across 0°,
stops in both failing cases, and that the comparison rejects a missing, an extra,
a wrong-degree, a wrong-mark, an early and a late row. One test runs the whole
path through `queryCrossings` in several pieces, with a crossing on a shared
instant. Each rule has a mutation proof.

A repository check fails if production code imports the scan or the comparison.

### On the phone

A new device test, split so that one body and pass can be run and reported on its
own. It prints each count and duration. The screen stays on and the app in front
for the whole run. Before it: the phone connected, and the installed test app
removed by the owner on the phone.

## 5. If a difference is found

The criteria stay open. The cause is investigated before anything changes; the
scan, the comparison and the solver are not adjusted just to pass, and a change
to production code is outside this task and raised first.

## 6. Results and limits

A pass: ZOD-TST-007 Done; ZOD-CRS-003 criterion 2 ticked and that task Done;
ZOD-CRS-004 criterion 4 ticked (that task stays In Progress for criterion 2).

What a pass does not show:

* that the ephemeris is right (ACC-1 does that): both sides read the same one;
* anything about a reversal no 10-minute sample sees (the only one measured,
  Neptune in 1920, is 0.0066″ and holds no degree);
* iOS, the backup source, other phones or a release build.

**Departure from the specification (owner decision, 2026-11-29):** "Automated tests in the pipeline" has all
unit tests, T-CRS-2 among them, run on every change. The real comparison runs
only on a phone, so it cannot block a pull request; only the computer tests are
in CI. No CI comparison on a computer build is added.

**Hand-off to ZOD-TST-017:** settle how Gate 1 treats this test.

## 7. Left to the builder

File, type and test names; where the shared test code sits and how the computer
tests reach it; how the device test is split; timeouts and progress output.
