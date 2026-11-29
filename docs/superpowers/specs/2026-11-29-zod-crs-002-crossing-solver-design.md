# ZOD-CRS-002: per-segment crossing solver (design)

Task: [ZOD-CRS-002](../../development/computation-engine/ZOD-CRS-002-implement-the-per-segment-crossing-solver-bisection-brent-newton.md).
Builds on: [ZOD-CRS-001 design](2026-11-28-zod-crs-001-segment-splitting-design.md).

## 1. Intent

Given the segments of one body (ZOD-CRS-001), find every moment its longitude
reaches a whole degree, in time order and accurate to CRS-A3, and say plainly
when that cannot be done.

**Non-goals:** filling `Crossing` and its retrograde mark (CRS-003); range and
row limits, several bodies, merging (CRS-004); the dense-scan oracle (TST-007);
rounding for display (WHL-021, XLS-013); isolate wiring (NFR-001).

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
equal to it. Closeness to a degree never creates a crossing.

**Exact comparison.** A position is a whole number of turns plus the port's
longitude, kept as two values. The turn count is taken from an anchor: the
previous point for a walked point, the lower bracket end for a solver evaluation,
the window's first instant for a search evaluation. It is the anchor's count, one
more when the longitude is more than 180° below the anchor's, one less when it is
more than 180° above. A degree is the same pair. They are compared turns first,
then longitude. No sum such as `l + 360k` and no shifted
difference such as `signedDegreesBetween` is ever used to decide "before",
"equal" or "past", because both round (`40.99999999999999 + 360` equals `401`).
This holds for samples, for the solver's evaluations and for the turning-point
search.

The design uses two other small numbers, and neither can create a crossing:

| Number | Only decides |
|---|---|
| 0.01″ and 1 s | when the search for an **already bracketed** crossing may stop |
| 1″ around a stationary point or a range end | where to look more closely |

### The points walked

The solver walks one time-ordered list of points:

* every sample of every segment (a shared boundary sample once);
* for each entry of the leap-second table, 1972-01-01 included, the instant 1 µs
  before it and the instant itself (only those inside the range);
* the turning points found below.

The list holds each instant once, wherever it came from.

Each neighbouring pair of points that goes from one side of a degree to the other
holds one crossing of it. A point exactly on a degree holds it; consecutive points
exactly on the same degree hold it once. A pair across a time step is treated as
section 6 says.

**Once per run.** Every stationary point of the splitter ends a run: at the turning
point `E` where the search below finds one, otherwise at the stationary instant.
A turn found near a range end ends a run too when the speed shows it; revolution
cuts do not. The point that ends a run belongs to the later run, so a turning
point on a degree is reported there and nowhere else.

Within a run the longitude moves one way, so it reaches a degree on a given turn
once. **A second time is never dropped or reported silently:**

* a degree of a stretch that a repeat of time passes again (section 6), already
  reached before the repeat, may be reached once more, and is not reported again;
* anything else means the longitude reversed where nothing shows a turn, and the
  search fails (section 7).

* The reported degree is the value reached, modulo 360: backward through 0°
  reports 0, never 359 or 360.
* **Ownership:** an event belongs to the segment whose `owns` is true for its
  instant, so a moment exactly on a segment boundary belongs to the later segment.
* **Direction** (owner decision, 2026-11-29): each event carries `retrograde`,
  from the longitude (the specification's "sign of the difference in the step"),
  as defined below.
* **Touch:** the longitude comes from one side of the degree and goes back to it.
  *Before* is the side of the earlier end of the last step before the point whose
  earlier end is off the degree; *after* is the side of the later end of the first
  step from the point whose later end is off it. A touch needs both, on the same
  side.
* A pair that repeats time (section 6) is not such a step: it never supplies
  direction or touch.

### Looking past a range end

Direction and touch must not depend on where the range was cut. So when the points
walked hold no *after* for a point exactly on a degree (the range ends there), the
solver asks the port **past the range end**: 2 seconds after it, then 4, 8 and so
on, up to 1 day, until the longitude is off the degree. That longitude's side is
*after*. *Before* is found the same way, back from the range start. The first step,
2 seconds, is longer than any time repeat (46 ms in 1972; a negative leap second
would repeat 1 s).

These points only describe: they add no crossing. The same probes check a turn
found from a range end (below).

| A probe | Result (for direction and touch) |
|---|---|
| falls outside the port's `coveredRange`, or the port answers `OutsideSupportedRange` | that side stays unknown; no failure. The supported range ends there, so no wider range exists to disagree |
| gets any other failure | the search fails (section 7) |
| finds the longitude still on the degree after 1 day | that side stays unknown |

### Direction of a crossing

`retrograde` means the longitude is decreasing. One rule per kind of event:

| Event | `retrograde` is the direction |
|---|---|
| A crossing found inside a pair, or a `DegreeJump` | of that pair's step |
| A point exactly on the degree | **of leaving it**: from the degree to *after* |
| The same, *after* unknown | of arriving: from *before* to the degree |
| The same, both unknown | of the segment |

**A crossing exactly at a turning point** therefore takes the direction **after**
the turn, wherever the range was cut:

| Turn exactly on the degree, inside the range or at either end of it | `retrograde` | `touch` |
|---|---|---|
| Forward, then backward (a highest point) | true | true |
| Backward, then forward (a lowest point) | false | true |

* It does not depend on which side of the turn the splitter put its stationary
  sample. So `retrograde` can differ from `segment.retrograde`: when the speed
  reaches zero after the true turn, the earlier segment owns the moment and the
  event still says the direction after the turn.
* One side is unknown only at the end of what the port answers, or when the
  longitude stays on the degree for a day. Then `touch` is false and the direction
  comes from the known side. No wider range exists to disagree with the first.
* A turn past the degree is not a crossing at the turn: it gives two crossings,
  each with the direction of its own step.

### Turning points near a whole degree

The splitter's stationary point is where the **speed** is zero. The longitude can
turn up to 0.0011″ beyond it (ZOD-CRS-001 spike, section 1), minutes away, so the
stationary sample alone cannot say whether a nearby degree is reached.

The solver searches the longitude itself where a **requested** degree lies within
1″ of the longitude at:

* **a stationary point:** for the highest longitude when the body turns
  retrograde, the lowest when it turns direct;
* **a range end** (a turn there may leave no stationary point in the range): for
  both the highest and the lowest.

**Window:** outward from that instant (inward from a range end) to whichever comes
first on each side: the first sample more than 1″ from its longitude (a
revolution cut does not stop the walk), a range end, halfway in time to a
neighbouring stationary point (for a range end, the nearest one), or the near point
of a pair that repeats time
(section 6). A search therefore never runs across a backward time step.

**Search:** evaluate the window's ends and three equally spaced instants between
them; keep the span between the neighbours of the best (of all tied bests); repeat
until the span is 1 µs or stops shrinking. `E` is the best of every instant
evaluated and every sample in the window; ties go to the earliest. A search ends
within about 120 evaluations; these are not part of the bound in section 5.

**A turn exists** only when `E` is beyond both window ends. Then `E` joins the
points walked and ends one run. Otherwise the longitude shows no turn there:
nothing is added, and the surrounding pairs are solved as usual. This is not a
failure. When two searches for the same extreme (both highest or both lowest) have
overlapping windows and each finds a turn, only the more extreme one is kept, or
the earlier on a tie.

**Every turn found joins the points walked.** It ends a run only when the speed
shows it. A stationary point's turn always does. A turn found from a range end
does when the speed is zero or changes sign between it and the end, or at one of
the probes past the end (2 s doubling to 1 day, as above). Where nothing past the
end can be asked, it does when the speed, going on as it does from the turn to the
end, reaches zero within a day. Any other probe failure fails the search.

A turn the speed does not show therefore ends no run, and a degree it passes twice
is seen twice: the search fails, wherever the range was cut, instead of counting
the reversal in one range and dropping it in another.

The ordinary rules then give the count, with no tolerance:

| True turning point | Crossings of `d` |
|---|---|
| short of `d`, by any amount | none |
| exactly `d` | one, at `E`, marked as a touch |
| past `d`, by any amount | two, one on each side, however close in time |

The splitter's segments and stationary points are not changed (CRS-A4).

The search assumes one turning point in the window. No station from 1900 to 2100
(primary source) is within 1.17″ of a whole degree, so the station search is not
expected to run on real data there; synthetic ports prove it. The range-end search
does run on real data, whenever a range end is within 1″ of a requested degree.
The backup source was not measured.

## 5. Finding the moment

The bracket is a pair of points: the longitude is before `d` at the lower end and
past it at the upper end. Every evaluation is strictly inside and replaces one
end, so the bracket stays valid.

1. **Estimate:** linear interpolation between the ends; the middle if that is not
   strictly inside.
2. **Corrections**, at most three: `t ← t − (l(t) − d) ÷ v` from the latest point,
   with `v` the **ephemeris speed** there (CRS-A1) and the difference taken the
   short way round.
3. A correction is **unsafe** when `v` is zero or against the step's direction,
   when the new instant is not strictly inside the bracket (checked in floating
   point before any conversion to a duration, and again after rounding to a
   microsecond, as the estimate is), or when the correction before it did not at
   least halve the deviation. At the first unsafe one, corrections stop.
4. **Closing probe:** when a point is within 0.01″ and the bracket is wider than
   1 second, the instant 0.5 s from it (from the latest, if several) toward the
   other end is evaluated. At most one probe is made toward each end.
5. Each evaluation is chosen in this order: the probe, if one is due, unused and
   strictly inside; else the estimate, if not yet made; else a correction, if
   corrections have not stopped and fewer than three have been made; else the
   middle of the bracket.

**It ends in exactly one of two ways:**

1. **Crossing:** a longitude exactly equal to `d`; or a bracket no longer than
   1 second holding a usable point. A **usable** point is an end of the current
   bracket, the pair's original lower end included but not its upper end, within
   0.01″. Of several, the smallest deviation, then the earliest.
2. **Failure:** the bracket reaches 1 µs with no usable point (section 7).

0.01″ alone is not enough: for slow bodies and near turning points the time could
be off by seconds or minutes, so both conditions apply. A searched instant lies
in `[a, b)` of its pair; `b` is returned only as a point exactly on the degree, or
by the leap-second rule of section 6. At
most about 45 evaluations are made for one crossing (one estimate, three
corrections, two probes, then halving a day-long bracket to 1 µs). The port
resolves about 40 µs (one Julian-day double), far inside both limits.

## 6. Real crossings and discontinuity events

| Result | Meaning | Guarantee |
|---|---|---|
| `DegreeCrossing` | The longitude reaches `d` at a representable instant | within 0.01″; instant within 1 s |
| `DegreeJump` | The longitude passes `d` between two instants 1 µs apart, at a leap second. No UTC instant has it at `d`: it happened inside the inserted second | the two instants and their longitudes; **no** 0.01″ claim (Moon 0.629″ measured, 0.641″ at its fastest) |

They are two types of one sealed `CrossingEvent`, so every consumer must handle
both and cannot read a jump as a crossing.

**The time-step pairs.** The pair of points 1 µs before a table entry and at it is
handled by what it does, checked in this order:

| The pair | Rule |
|---|---|
| **Repeats time:** its longitude moves against the sign of the speed at its earlier point (1972-01-01, where TT steps back 46 ms; a negative leap second would too) | The pair itself yields nothing. The stretch before and after repeats; a degree in it already reached may be reached once more, and is reported once |
| Moves with the speed, at a **leap second** (an entry whose TAI − UTC is larger than the entry before it) | If it passes `d`: a `DegreeCrossing` at whichever of the two is within 0.01″ (the earlier first), else a `DegreeJump` |
| Anything else, no movement included | An ordinary pair (section 5) |

In the first two cases, a pair that passes a requested degree ends in failure when
its longitudes differ by more than 1.5 times the motion of one second, at the
larger of the two speeds. So does a leap-second jump that holds two whole degrees,
a degree its earlier point is exactly on counted as one of them.

So with a repeating pair:

* a range holding both instants of a repeated degree reports it once, the first;
* a range holding only one of them, either one, reports that one;
* nothing is reported backward.

A pair passing `d` anywhere else is searched as in section 5; a jump there that
leaves no usable point ends in failure.

The 28 time-scale steps from 1900 to 2100 hold no whole degree with the primary
source (ZOD-CRS-001 design section 7). Other discontinuities (delta T before 1972,
data-file joins) were not measured. These rules are proved on synthetic ports.

## 7. Failure behaviour

The result is sealed:

| Result | When | Carries |
|---|---|---|
| Success | every requested crossing resolved | body, events in time order |
| Ephemeris failure | the port failed for any instant asked of it (R-2), except a probe past a range end at the edge of what it answers (section 4) | the port's `EphemerisFailure` |
| Unexplained jump | section 5, ending 2; or a time-step jump too large or holding two degrees (section 6) | body, degree, both instants and longitudes |
| Unshown reversal | a requested degree reached a second time in a run, not by a repeat of time (section 4) | body, degree, when first reached, and the point showing it again |

* **All or nothing.** A failure returns no events, from the first problem met. A
  table with a row missing would be wrong data shown as complete.
* **No weaker answer.** There is no iteration cap and no fallback to a result that
  has not met section 5. Every search shrinks a whole number of microseconds, so
  it always ends.
* A degree outside 0 to 359 is an `ArgumentError`.
* On the backup source, which converts time its own way, a step there that moves
  with the motion, holds a degree and leaves no usable point would end in
  "unexplained jump". Not measured.

### What can still be missed or listed twice

No case creates a crossing that the port's longitudes do not show. "Real data"
means Swiss Ephemeris, 1900 to 2100, as measured by ZOD-CRS-001: one reversal
under 0.01″ (Neptune, 1920, no whole degree within 971″), and no stationary point
within 1.17″ of a whole degree.

| Case | Result | Why it is accepted |
|---|---|---|
| A reversal no sample and no search evaluates: shorter than the splitter's sampling (under 1 minute, or faster than the body's bound), or one the speed does not show lying between samples | its extra crossings are missed, silently | No sampled method can see it. On real data the speed shows every reversal found |
| Inside an ignored reversal, a degree the longitude passes only within the 0.0011″ gap | one crossing instead of three | The only ignored reversal is 971″ from any degree |
| A turn wholly inside an inserted leap second, both step points short of the degree | two crossings missed | The port returns no value reaching the degree. It needs a stationary point beside a leap second and on a degree: none is within 1.17″ of one |
| The once-only allowance of a repeat of time left unused, because the expected second reach falls on a point exactly on the degree that follows another such point; the allowance then stays for the rest of the run | one later reversal of that degree that the speed does not show is dropped, silently, instead of failing | Synthetic only: it needs two consecutive walked points exactly on the degree inside a repeated stretch, and then a reversal nothing shows. Neither has been seen on real data |
| A turn the search cannot see: beyond halfway to the next station in a tiny reversal, or cut off from its station by a repeat of time | an explicit failure if the points walked show the degree twice; otherwise its two crossings are missed | Needs a degree within 0.0011″ of a turn: no real station is within 1.17″ |
| A real turn at a range end whose stationary instant is more than a day past it, or between two probes of one sign | an explicit failure, nothing missed | The measured gap is minutes (hours at most on the backup source, estimated) |
| At the end of the supported range or coverage, a reversal the speed does not show while the speed happens to be slowing to zero within a day | counted as a turn: two crossings | Its data are those of a real turn; nothing the port can answer separates them |
| Two ranges sharing an end instant, the longitude exactly on a degree there | both list it | Each range is inclusive; ZOD-CRS-004 removes the duplicate when it joins ranges |

## 8. Output

* `DegreeCrossing`: degree 0 to 359, UTC instant (full precision, not rounded),
  longitude there, `retrograde`, the owning `MotionSegment`, and `touch` (the
  longitude arrives at the degree and goes back without passing it).
* `DegreeJump`: degree, the two UTC instants and longitudes, `retrograde`, and the
  segment owning the earlier instant.
* Events are ordered by instant, a jump by its earlier one. Instants strictly
  increase.
* One entry point takes the port, a `SegmentSplitSuccess`, an optional set of
  degrees (all when absent) and an optional leap-second table.
* Derived, never persisted. It does not replace `Crossing`, which CRS-003 builds.

## 9. Verification

**Host, synthetic ports with analytic answers.**

* Each crossing within 0.01″ and 1 s of the analytic root; counts against an
  independent walk; time order; triple crossing.
* Ownership: sample, station, revolution cut, range start and end, single-sample
  segment, an instant just before a boundary; 0° forward and backward.
* **No false crossing:** a longitude short of a degree by one unit in the last
  place, after passing 0° and a turn, gives none. A turning point short of a degree
  by amounts up to 1″ gives none; exact gives one touch; over gives two. With the
  speed zero minutes before and after the true turn, doubled turns, across 0°, and
  at a range end with no stationary point in the range. A crossing on a range end
  or a single instant has the direction and touch a wider range gives; the end of
  the supported range, the port's coverage, a failing probe and a day on the
  degree. A speed that changes sign
  while the longitude does not turn gives one crossing and no failure.
* **Nothing dropped or doubled:** a reversal the speed does not show fails in every
  range that sees it, at coverage ends too; a real turn near a range end counts,
  or fails when the speed cannot show it; a repeat forgives only the degrees it
  passes again, and once.
* Time steps: leap-second and repeating pairs, with and without a degree; ranges
  starting and ending inside a repeat, each also starting or ending close enough
  to the degree that the range-end search runs; a stationary search beside a
  repeat; a revolution cut inside it; an entry where the longitude does not step;
  a jump away from a step, and one too large for its step.
* Turn counts of solver and search evaluations on both sides of 0°; two searches
  that find one turn; coinciding points.
* Failures: each result of section 7, with no events returned.
* Speeds that are zero, nearly zero, wrong in sign or in size (halving still
  converges); the evaluation bound; several `maxStep` values; degree filter. Each
  rule has a mutation proof. Port calls per crossing are counted.

**Device (production port), in one new test file.**

* Mercury, April and May 2023, degree 40: three crossings, direct, retrograde,
  direct, within (21:08, 21:09] on 10 April, (00:57, 00:58] on 4 May and
  (18:07, 18:08] on 25 May (UTC; the ZOD-CRS-001 one-minute scan, independent of
  the solver, same library), each within 0.01″. This closes ZOD-CRS-001
  criterion 1 and that task.
* Every body and the node over 2023 (the Moon over January 2023): every event a
  `DegreeCrossing` within 0.01″.
* 1971-12-30 to 1972-01-03 and 2016-12-30 to 2017-01-03: no jump and no failure.
* A range ending at one of the Mercury moments, so the range-end search runs: no
  turn and no failure.
* Every body over the whole supported range (the Moon over sampled periods): no
  failure and no jump.

Task criteria: T-CRS-1 is the 0.01″ check on every `DegreeCrossing` (a
`DegreeJump` is not a crossing moment); T-CRS-3 is the 0° tests; convergence
independent of the splitting step is the `maxStep` tests.

### Phone testing: no data loss

**Owner decisions, 2026-11-29:** device verification uses the owner's physical
Android device only; no emulator is started; nothing uninstalls, overwrites or
modifies the installed app or its data without the owner's explicit approval. If
testing needs it, a separate debug application id may be used; the production id
stays unchanged. ZOD-CRS-002 stays In Progress until device verification passes.

From the pinned Flutter tool's source: a device test run removes the app
afterwards unless told not to; if installing over an installed app fails, it
uninstalls that app; and it reads the application id from before the build when it
stops or removes the app. So no Flutter tool command touches the device.

1. A debug build gets the id `com.zodiann.app.devicetest` **only** when the Gradle
   property `zodiannDeviceTest` is set. Without it, debug and release builds keep
   `com.zodiann.app`.
2. Build on the computer, from `apps/astro_mobile`, with the pinned Flutter:
   `<pinned Flutter>/bin/flutter build apk --debug --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/<test file>`.
3. Read the built package's id (`aapt2 dump packagename <apk>`). Anything but
   `com.zodiann.app.devicetest` stops the run.
4. Read-only checks, failing closed: the installed `com.zodiann.app`'s version,
   first-install and last-update times, recorded; `com.zodiann.app.devicetest`
   absent for every user of the device. If it is present, the run stops for the
   owner.
5. `adb -s <device id> install -R -t <apk>`. `-R` asks Android not to replace a
   package; the safety rests on steps 3 and 4, which together mean there is
   nothing for the install to replace.
6. Start it, `adb -s <device id> shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`,
   and read the process's log until the tests end. The device log is not cleared.
7. Afterwards the recorded facts of `com.zodiann.app` must be unchanged.
8. Never on the device: `flutter run`, `test`, `drive` or `install`, Gradle
   connected tests, IDE run configurations, `adb install -r`, `adb uninstall`,
   `pm clear`.
9. The test app stays until the owner asks for its removal. While installed it
   also answers `zodiann://` links. A rerun needs the owner to approve removing or
   replacing it.
10. If the test cannot be run under these rules, device verification stays
    outstanding.

Documents write `-d <device id>`, never the id.

## 10. Departures

From the task and specification text (owner decisions, 2026-11-29):

| Text | Decided | Why |
|---|---|---|
| `v` measured over one minute ("Degree crossings", task details) | The ephemeris speed | CRS-A1, in the accuracy section that overrides other computation rules; no extra calls |
| "Display the resulting moment to the second" (CRS-A5) | The core keeps full precision; screen and export round | Rounding in the core could move the Moon up to 0.32″, past CRS-A3 |

From the ZOD-CRS-001 design, its code comments and the ZOD-CRS-003 task text
(owner decisions, 2026-11-29):

| Earlier | Decided | Why |
|---|---|---|
| Brackets are neighbouring samples | Turning points and time-step instants are added | Neither a nearby turn nor a time step can be judged from the samples alone |
| Brackets decide ownership; `owns` must not discard a result (`MotionSegment` comment) | Ownership is `owns(instant)`; the comment is updated | Added points have instants, not sample pairs; no result is discarded |
| A segment crosses a degree at most once (CRS-A2) | Inside the 0.0011″ gap near a turn, one segment can own both crossings, each owned by the segment covering its time | The resolution limit ZOD-CRS-001 criterion 4 already names; no station from 1900 to 2100 (primary source) comes near a degree there |
| Direction is the segment's ("which direction the segment was moving", CRS-003) | The event's `retrograde`, from the longitude (section 4) | Near a turn the speed's segment and the longitude's direction can differ |

The ZOD-CRS-002 and ZOD-CRS-003 task files get notes; the owner edits the
specification.

## 11. Hand-offs

| Task | Hand-off |
|---|---|
| CRS-003 | The mark comes from the event's `retrograde`; CRS-003 decides what a touch and a jump show |
| CRS-004 | Pass sign and degree filters as the degree set; merge bodies by time; handle both event types and surface every failure kind, never as an empty table; remove a duplicate on an instant two ranges share |
| WHL-021, XLS-013 | Round to the second for display; decide how a jump and a touch are shown |
| EPH-007 | The solver and the adapter receive the same leap-second table |
| TST-007 | A touch counts once; near a turning point and at a time step the oracle needs its own tolerance |
| TST-008 | T-CRS-1 applies to `DegreeCrossing` |
| NFR-004 | Port calls per crossing, measured |
