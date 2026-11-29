# ZOD-CRS-003: the retrograde mark on crossing results (design)

Task: [ZOD-CRS-003](../../development/computation-engine/ZOD-CRS-003-implement-the-retrograde-mark-on-crossing-results.md).
Builds on: [ZOD-CRS-002 design](2026-11-29-zod-crs-002-crossing-solver-design.md).

## 1. Intent

Turn the events of a crossing search into `Crossing` records (moment, body,
degree, retrograde mark), the rows the degree-crossing query (ZOD-CRS-004) and
the table will show (WH-17, WH-18).

**Non-goals:** changing the solver; range and row limits, several bodies,
merging and removing duplicates (CRS-004); the full dense-scan oracle (TST-007);
rounding and display (WHL-021, XLS-013).

## 2. Constraints

* Pure Dart in `astro_core` (ARCH-2); synchronous, no state, safe in a
  background isolate (ARCH-1). No new dependency.
* `findDegreeCrossings`, the event types and the fields of `Crossing` do not
  change. `Crossing` is the specification's data model.
* Derived, never persisted (DATA-2).

## 3. Approaches

| | Approach | Trade-off |
|---|---|---|
| 1 | **Chosen.** A function, `crossingsFrom(CrossingSearchSuccess) → List<Crossing>`, in its own file | The solver's results stay separate from the data model; a caller makes one more call |
| 2 | A `crossings` property on `CrossingSearchSuccess` | Shorter call; ties the solver's types to the data model |
| 3 | The solver returns `Crossing` records | Changes a verified contract and loses the difference between a touch, a jump and a crossing |

## 4. Behaviour

One row for each event, in the same order. The list cannot be changed.

| Field | Value |
|---|---|
| `timeUtc` | the event's `instant`, at full precision |
| `body` | the result's `body` |
| `degree` | the event's `degree` (0 to 359) |
| `retrograde` | the event's `retrograde` |

* **The mark** comes from the event, which takes it from the longitude (the
  specification's "sign of the difference in the step"). It is never read from
  `segment.retrograde` or from a speed. Near a turn the two can differ.
* **A crossing found by a retrograde body several times** is several rows, each
  with its own mark (WH-18).
* **A touch** (the longitude reaches the degree and goes back) is one ordinary
  row. Its mark is the direction after the turn: a body turning retrograde on a
  degree is marked retrograde, although it arrived moving forward.
* **A leap-second jump** (`DegreeJump`) is one ordinary row, timed at
  `before.timeUtc`, the last instant before the inserted second. No crossing is
  dropped. The longitude there is **not** within 0.01″ of the degree (up to
  about 0.64″ for the Moon), so T-CRS-1 does not apply to such a row.
* **The node** needs no special case: its longitude only decreases, so every row
  is marked retrograde. Showing it as "mean ℞" is a display matter.
* Neither a touch on a whole degree nor a jump over one appeared in the
  ZOD-CRS-001 and ZOD-CRS-002 measurements (Swiss Ephemeris, 1900 to 2100).
  Both are proved on synthetic motion.
* **Failures** are not an input: the function accepts only a success, so a
  failed search cannot become an empty or partial list through it.
* A row does not say whether it was a touch or a jump. A consumer that needs
  that reads the events.

The comment on `Crossing` states the two cases in which a row differs from a
plain crossing (touch direction, jump moment).

## 5. Verification

**Host, synthetic motion with analytic answers.** No device run: the function
only copies fields and calls no ephemeris.

* Forward, retrograde, forward over one degree: three rows marked false, true,
  false.
* An event whose direction differs from its segment's takes the event's, in
  both senses.
* Backward through 0°: degree 0, marked retrograde.
* A touch at a highest and at a lowest point; a leap-second jump, both ways of
  motion; the node; an empty result; field copying, order and an unchangeable
  list.
* A small-step comparison over retrograde motion, with an oracle that does not
  use the solver: the same number of rows, the same degrees, times within the
  step and the same marks.
* A mutation proof for each rule, reading `segment.retrograde` included.

**Acceptance criteria.**

* Criterion 1 is verified by the tests above, read as the task note says: "moving
  backward" is the event's direction.
* Criterion 2 (T-CRS-2) stays open until ZOD-TST-007 runs the specification's
  comparison against real output. The synthetic comparison above does not close
  it. ZOD-CRS-003 stays In Progress until then. ZOD-CRS-004 may start once this
  task is implemented, its host tests pass and its code review is passed.

## 6. Left to the builder

File and test names, and how the tests build their motions.

## 7. Hand-offs

| Task | Hand-off |
|---|---|
| CRS-004 | Call `crossingsFrom` on each body's success, then merge by time and remove the duplicate on an instant two ranges share. Surface failures before it |
| TST-007 | Closes criterion 2 of this task. A touch is one row; near a turn and at a time step the oracle needs its own tolerance |
| TST-008 | T-CRS-1 does not apply to the row of a jump |
| WHL-021, XLS-013 | A touch and a jump are ordinary rows. Rounding a jump's moment to the nearest second would show the instant after the leap second |
