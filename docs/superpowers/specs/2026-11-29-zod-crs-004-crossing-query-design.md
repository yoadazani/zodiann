# ZOD-CRS-004: the degree-crossing query (design)

Task: [ZOD-CRS-004](../../development/computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md).
Builds on the [ZOD-CRS-002](2026-11-29-zod-crs-002-crossing-solver-design.md)
and [ZOD-CRS-003](2026-11-29-zod-crs-003-retrograde-mark-design.md) designs.

## 1. Intent

One entry point for the wheel's "Degree crossings" panel (WH-16, WH-17, WH-20):
every crossing of the asked degrees, by one body or all except the Moon, in a
date range, with the product limits enforced in the core.

**Non-goals:** changing the splitter, the solver or `crossingsFrom`; isolate
wiring, progress and cancel (ZOD-NFR-001); the filter controls, display,
rounding and messages (ZOD-WHL-020, WHL-021); export (ZOD-XLS-013); the
brute-force comparison (ZOD-TST-007).

**Anti-goals:** a failure shown as an empty or partial table; a count changed by
the row cap; the Moon computed for "all"; a second definition of a limit.

## 2. Constraints

* Pure Dart in `astro_core` (ARCH-2). No new dependency.
* Synchronous, no state, request and result sendable between isolates (ARCH-1).
* Derived, never persisted (DATA-2).

## 3. Approaches

| | Approach | Trade-off |
|---|---|---|
| 1 | **Chosen.** One function returns one result: split and search each body over the whole range, merge, cap | Smallest; checkable against the existing functions body by body. No progress report; ZOD-NFR-001 can add an optional per-body one without breaking callers |
| 2 | Results handed back body by body | Progress comes free, but merging, the cap and failures move to the caller, and a single-body query still shows none |
| 3 | The range computed in pieces | Finer progress and less memory, but each cut is a range edge, where turning points are treated differently and two pieces can report one crossing |

## 4. Behaviour

Names may change in the plan; the behaviour may not.

```dart
CrossingQueryResult queryCrossings(
  EphemerisPort port,
  CrossingQuery query, {
  LeapSecondTable? leapSeconds,
});
```

**The request** holds:

| Field | Meaning |
|---|---|
| bodies | a sealed choice: one `Body`, or all except the Moon. There is no free set of bodies |
| start, end | UTC instants, both included |
| sign | a `ZodiacSign`, or any |
| degree in sign | 0 to 29, or any |
| all rows | false by default (the cap applies); true for export |

* **All except the Moon** is every other `Body`, the mean node included: Sun,
  Mercury to Pluto, node. The Moon is computed only when it is the one body.
* **Filters** become the degree set the solver gets: sign × 30 + degree in sign.
  Either may be absent; with both absent every degree is asked for. A crossing
  of 30° is 0° Taurus.
* A non-UTC instant or a degree in sign outside 0 to 29 is a programming error
  (`ArgumentError`).

**Limits**, each defined once and public:

* span: `end − start` at most 3,660 days of 24 hours;
* rows: at most 2,500;
* dates: both instants inside `SupportedDateRange`.

**The result** is one of:

* **Success:** the rows in time order (two bodies at one instant: `Body` order),
  and the total number of crossings found. Without "all rows", the rows are the
  first 2,500; the total is never capped. Every body is computed in full even
  when the cap is already passed.
* **Rejected**, with one reason, tested in this order: the end is before the
  start; an instant is outside the supported range; the span is too long.
  Nothing is asked of the port.
* **Failed:** the body and the solver's `CrossingSearchFailure`; a split failure
  is reported as `CrossingEphemerisFailure` with the same cause. The first
  failure in `Body` order ends the query with no rows.

**For each body:** `splitIntoSegments`, `findDegreeCrossings` with the degree
set and the leap-second table, `crossingsFrom`. The range is never cut, so there
are no shared-edge duplicates to remove.

**Looking past the range ends.** The solver asks about instants up to about a
day beyond either end to settle direction and turns. This adds no row. The query
wraps the port it is given in `SupportedRangeEphemeris`, so no caller's port is
read outside the supported range. This is the meaning of the ZOD-FND-011
record's "the solver never probes beyond To".

## 5. Verification

**Host, synthetic motion.**

* The result equals each body's `crossingsFrom` rows, merged.
* A port that records its calls: "all" never asks for the Moon, and a rejected
  request asks nothing; the given port is never read outside the supported
  range.
* Filters: sign, degree, both, neither.
* The cap: exactly 2,500 and above, with the first rows by time and the exact
  total; "all rows" returns everything.
* Limits: 3,660 days and one microsecond more; one microsecond outside each end
  of the supported range; a long range from late 2090; the order of reasons.
* Failures: a split failure and each solver failure, in a later body too.
* The whole query through `Isolate.run`.
* A mutation proof for each rule.

**Phone.** A device test runs the query on the real Swiss Ephemeris adapter over
3,660 days, for "all" and for the Moon, with every degree (the heaviest case),
and a range ending at the last supported instant. Each timed query must finish in
under 20 seconds (2 seconds a year, held for "all" as a whole too). It checks
that "all" has no Moon row and that the Moon result is capped with its true
total. It runs on a physical device under the separate test application id.

**Acceptance criteria.**

* 1 and 3: host tests, confirmed on the device.
* 2: the device timing. The mid-range measurement is ZOD-NFR-004's. (The
  criterion also names ZOD-NFR-003, which measures the Square.)
* 4 (T-CRS-2): stays open until ZOD-TST-007 compares this query, with all rows,
  against its small-step scan. ZOD-CRS-004 stays In Progress until then.
  ZOD-TST-007 may start once this task's host tests and code review pass.

## 6. Left to the builder

Type, file and test names; how the tests build their motions; the dates the
device test times.

## 7. Hand-offs

| Task | Hand-off |
|---|---|
| TST-007 | Compare against `queryCrossings` with all rows; closes criterion 4 here and criterion 2 of CRS-003 |
| NFR-001 | Build the port inside the isolate; progress and Stop are its own. If it ever cuts the range, it must remove shared-instant duplicates and show the rows match |
| WHL-020 | Read the limits from the core. The span is elapsed time: a local From and To 3,660 calendar days apart can be an hour over across a clock change, so adjust the end instant. Handle each rejection reason |
| WHL-021 | Show the total, not the row count; never show a failure or rejection as an empty table. Under filters that always set a degree, the cap is not reached (estimate: about 1,600 rows at most) |
| XLS-013 | Ask for all rows |
