# ZOD-EPH-005 + ZOD-TST-003: Retrograde Marking and Position Format Implementation Plan

> **For agentic workers:** execute with superpowers:executing-plans, sequentially in one session (see Execution). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give every screen one way to say how a body moves and where it stands (sign, degree, floored minute), and prove the retrograde marking against a published table (T-EPH-3).

**Architecture:** Two pure pieces in `astro_core`: `motionOf` and `ZodiacPosition`. T-EPH-3 is a small shared judgement in the app's `integration_test/support/`, run on the host against a stand-in port and on a physical Android phone against the production Swiss Ephemeris port.

**Tech Stack:** Dart 3.14.0, Flutter 3.50.0 (pinned), `package:test`, `integration_test`. No new dependency.

**Spec:** [`../superpowers/specs/2026-11-30-zod-eph-005-retrograde-position-format-design.md`](../superpowers/specs/2026-11-30-zod-eph-005-retrograde-position-format-design.md). Tasks: [`ZOD-EPH-005`](../development/computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md), [`ZOD-TST-003`](../development/testing-qa/ZOD-TST-003-author-the-retrograde-marking-regression-test-t-eph-3.md).

## Global Constraints

- Branch `task/ZOD-EPH-005-ZOD-TST-003-retrograde-position-format` (from `main` @ `376d1b1`). Commit format `<type>(<TASK-ID>): <summary>` with the session's attribution trailers.
- Retrograde is `speed < 0` from the ephemeris, never a difference of two positions. The node is always mean ℞, from `Body.hasConstantMeanRetrograde`.
- `sign = ⌊l ÷ 30⌋`, `degree = ⌊l mod 30⌋`, `minute = ⌊(l mod 30 − degree)·60⌋`. The minute is rounded down, never to nearest.
- The sign key is `ZodiacSign`; define no other. Normalize with `normalizeDegrees`, never a bare `% 360`.
- `astro_core` stays pure Dart with no localization and no display words.
- Do not edit `lib/src/crossings/**`, `lib/src/crossing.dart`, the ephemeris packages or any app `lib/` file. (A change to the crossing or Swiss code would require rerunning the dense-scan phone comparison.)
- No task criterion is reworded.
- Before every commit, `dart run melos run lint` from the root exits 0 and the touched host test files pass. The full `dart run melos run test` is Task 4 step 2, and again after any review fix.
- T-EPH-3 against the real ephemeris runs only on a phone (owner decision, 2026-11-30); CI runs the classifier tests and the judgement against a stand-in port. This departs from the specification's "Automated tests in the pipeline".
- Documents write `-d <device id>`, never the id. Physical phone only; no Flutter tool command touches it.

## Review Focus

1. A speed of exactly `0.0` or `-0.0` is **direct** (Task 1).
2. A longitude a hair below a whole minute, under 8°, shows the lower minute (Task 2).
3. `360.0`, negative and tiny-negative longitudes give a position inside Aries…Pisces; NaN and infinity throw (Task 2).
4. A port that fails during the T-EPH-3 walk must produce mismatches, never a pass (Task 3).
5. A walk that samples nothing, or too little, must fail: the asserted and retrograde counts are checked (Tasks 3 and 4).

## Files

| File | Responsibility |
|---|---|
| Create `packages/astro_core/lib/src/ephemeris/body_motion.dart` | `BodyMotion`, `motionOf` |
| Create `packages/astro_core/lib/src/zodiac/zodiac_position.dart` | `ZodiacPosition` and its `17°03′` text |
| Modify `packages/astro_core/lib/astro_core.dart` | Two exports, alphabetical |
| Create `packages/astro_core/test/ephemeris/body_motion_test.dart` | Classification |
| Create `packages/astro_core/test/zodiac/zodiac_position_test.dart` | Values, boundaries, text |
| Create `packages/astro_core/test/accuracy/zodiac_position_exact_test.dart` | Sweep against an exact integer oracle |
| Create `apps/astro_mobile/integration_test/support/retrograde_windows.dart` | Published windows and the judgement |
| Create `apps/astro_mobile/test/retrograde/retrograde_windows_test.dart` | Judgement on the host |
| Create `apps/astro_mobile/integration_test/retrograde_marking_test.dart` | T-EPH-3 on the phone |

All commands use the pinned SDK, prepended so that it wins over the global Flutter: `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"`. Android tools are not on `PATH`; for Task 6 also: `export PATH="$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/build-tools/36.0.0:$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/platform-tools:$PATH"`.

---

### Task 1: Motion of a body

**Files:** Create `body_motion.dart`, `body_motion_test.dart`; modify `astro_core.dart`.

**Interfaces:**
- Consumes: `Body.hasConstantMeanRetrograde`, `EclipticPosition.speed`.
- Produces:

```dart
/// How a body is moving, for marking it (spec "Retrograde", WH-5, WH-15).
enum BodyMotion { direct, retrograde, meanRetrograde }

BodyMotion motionOf(Body body, EclipticPosition position);
```

- [ ] **Step 1: Write the failing test** (positions built with `EclipticPosition(longitude: 10, speed: s)`):
  - `'a negative speed is retrograde for every physical body'`: for each `Body` except `node`, speeds `-1.2` and `-1e-12` give `BodyMotion.retrograde`.
  - `'zero, minus zero and a positive speed are direct'`: for each non-node body, speeds `0.0`, `-0.0`, `1e-12`, `0.98` give `BodyMotion.direct`.
  - `'the node is mean retrograde whatever its speed'`: `Body.node` with speeds `-0.05`, `0.0`, `0.05` gives `BodyMotion.meanRetrograde`.
- [ ] **Step 2:** In `packages/astro_core`: `dart test test/ephemeris/body_motion_test.dart`. Expected: compile failure, `motionOf` undefined.
- [ ] **Step 3:** Implement: the constant flag first, then `speed < 0`. The doc comment says the speed comes from the ephemeris, and that ℞ on the wheel is for `retrograde` only. Export from `astro_core.dart`.
- [ ] **Step 4:** Same command. Expected: 3 tests pass.
- [ ] **Step 5: Commit** `feat(ZOD-EPH-005): classify a body's motion from its speed`.

---

### Task 2: Sign, degree and minute

**Files:** Create `zodiac_position.dart`, `zodiac_position_test.dart`, `zodiac_position_exact_test.dart`; modify `astro_core.dart`.

**Interfaces:**
- Consumes: `ZodiacSign`, `normalizeDegrees`.
- Produces:

```dart
/// A longitude as sign, whole degree in the sign (0…29) and whole minute (0…59).
final class ZodiacPosition {
  /// Throws [ArgumentError] if [longitude] is NaN or infinite.
  factory ZodiacPosition.fromLongitude(double longitude);

  final ZodiacSign sign;
  final int degree;
  final int minute;

  /// `17°03′`: the degree unpadded, the minute two digits, U+00B0 and U+2032.
  String get degreeMinute;
  // ==, hashCode over the three fields; toString: 'ZodiacPosition(scorpio 17°03′)'
}
```

The only constructor reachable from outside is the factory (the generative one is private).

- [ ] **Step 1: Write the failing tests** in `zodiac_position_test.dart`. `below(x)` is the next double toward zero (decrement the bits through `ByteData`). Each case asserts `sign`, `degree`, `minute`:

| Longitude | Expected |
|---|---|
| `0.0`, `-0.0`, `360.0`, `-1e-15` | aries 0 0 |
| for k in 0…11: `k * 30.0` | `ZodiacSign.values[k]` 0 0 |
| for k in 0…11: `below((k + 1) * 30.0)` | `ZodiacSign.values[k]` 29 59 |
| `29 + 59.99 / 60` | aries 29 59 |
| `14 + 32.99 / 60` (criterion 2: not 33) | aries 14 32 |
| `227.0665` | scorpio 17 3 |
| `0.016666666666666666` | aries 0 0 |
| `0.15` | aries 0 8 |
| `14 + 32 / 60` (stored just under 14°32′) | aries 14 31 |
| `390.5` | taurus 0 30 |
| `-10` | pisces 20 0 |

  - `'rejects NaN and infinite longitudes'`: `double.nan`, `double.infinity`, `double.negativeInfinity` throw `ArgumentError`.
  - `'writes the degree unpadded and the minute in two digits'`: `degreeMinute` of `227.0665` is `'17°03′'`; of `0.0` is `'0°00′'`; of `29 + 59.99 / 60` is `'29°59′'`; `fromLongitude(227.0665).degreeMinute.runes` equals `[0x31, 0x37, 0xB0, 0x30, 0x33, 0x2032]`.
  - `'equal positions are equal'`: `fromLongitude(227.0665) == fromLongitude(227.0660)` with equal `hashCode`; unequal to `227.09`, to `228.0665` and to `257.0665`.

- [ ] **Step 2: Write the exact sweep** in `test/accuracy/zodiac_position_exact_test.dart` (imports `show ZodiacPosition`). The oracle uses no floating-point arithmetic: read the double's bits as `l = mantissa × 2^exponent` (here the exponent is always negative when `l < 360`), and compute `⌊l·60⌋` as `(BigInt.from(mantissa) * BigInt.from(60)) >> -exponent` (zero gives 0); then `total ~/ 1800`, `total % 1800 ~/ 60`, `total % 60`. Test `'matches exact arithmetic around every whole minute'`: for `t` in `0..21600`, take the double `t / 60` and its neighbours up to 4 steps each way (only upward from `t = 0`, since stepping the bits of `0.0` downward does not give a number), skip values of at least 360, compare `(sign.index, degree, minute)` with the oracle, collect differences, expect the list empty and the number of values checked greater than 190,000.
- [ ] **Step 3:** `dart test test/zodiac/zodiac_position_test.dart test/accuracy/zodiac_position_exact_test.dart`. Expected: compile failure, `ZodiacPosition` undefined.
- [ ] **Step 4:** Implement. `l = normalizeDegrees(longitude)`, `whole = l.floor()`, `sign = ZodiacSign.values[whole ~/ 30]`, `degree = whole % 30`, and the minute by this algorithm, with its reason in a comment:

```dart
final fraction = l - whole; // exact
final high = fraction * 64; // exact
final low = fraction * 4; // exact
final product = high - low; // fraction × 60, rounded to nearest
var minute = product.floor();
// (high − product) − low is the exact rounding error. Rounding never crosses a
// representable whole number, so only a product rounded up onto one is high.
if (product == minute && (high - product) - low < 0) minute--;
```

Export from `astro_core.dart`.
- [ ] **Step 5:** Same command, then `dart test` in the package. Expected: all pass; record the count.
- [ ] **Step 6: Commit** `feat(ZOD-EPH-005): split a longitude into sign, degree and floored minute`.

---

### Task 3: The T-EPH-3 judgement, on the host

**Files:** Create `integration_test/support/retrograde_windows.dart`, `test/retrograde/retrograde_windows_test.dart` (both under `apps/astro_mobile`).

**Interfaces:**
- Consumes: `motionOf`, `BodyMotion`, `EphemerisPort`, `EphemerisSuccess`, `Body` (import with `show`).
- Produces:

```dart
/// One published retrograde period: the published calendar days of its two
/// stations (the source names no time zone), held as UTC midnights.
final class RetrogradeWindow {
  RetrogradeWindow(this.body, {required this.retrogradeDay, required this.directDay});
  final Body body;
  final DateTime retrogradeDay;
  final DateTime directDay;
}

final List<RetrogradeWindow> publishedRetrogradeWindows;

typedef RetrogradeJudgement = ({int asserted, int retrograde, List<String> mismatches});

RetrogradeJudgement judgeRetrogradeWindow(EphemerisPort port, RetrogradeWindow window);
```

**The published table** (copy these lines and the source into the file's header comment). SkyEye by Obliquity, L. M. Stockman and D. Harper, "calculated from the JPL DE406 solar system ephemeris", retrieved 2026-11-30:

| Page | Line | Day |
|---|---|---|
| <https://obliquity.com/skyeye/archive/2023/venus.html> | "stationary in ecliptic longitude: direct → retrograde" | 2023-07-23 |
| same | "stationary in ecliptic longitude: retrograde → direct" | 2023-09-04 |
| <https://obliquity.com/skyeye/archive/2023/mercury.html> | "stationary in ecliptic longitude: direct → retrograde" | 2023-04-21 |
| same | "stationary in ecliptic longitude: retrograde → direct" | 2023-05-15 |
| same | "stationary in ecliptic longitude: direct → retrograde" | 2023-08-23 |
| same | "stationary in ecliptic longitude: retrograde → direct" | 2023-09-15 |

The comment also says: the pages give days without a time of day or time zone; their right-ascension stations are different lines and are not used.

**Judgement rules:** sample 12:00 UTC of every day from `retrogradeDay − 30` to `directDay + 30` inclusive, skipping the two station days. Required motion: `retrograde` for days strictly between the station days, otherwise `direct`. `asserted` counts the samples, `retrograde` those that require retrograde. A mismatch line is `'${body.name} ${instant.toIso8601String()}: expected ${required.name}, got ${actual.name}'`, or `'${body.name} ${instant.toIso8601String()}: $result'` when the port does not return `EphemerisSuccess`.

- [ ] **Step 1: Write the failing host test.** A stand-in `EphemerisPort` takes two station instants: speed `-0.5` when `retroFrom <= t < directFrom`, else `1.0`; `coveredRange` is 1900 to 2101; `meanAscendingNode` throws `UnimplementedError`; an optional flag makes `position` return `OutOfCoveredRange`. It also takes the expected `Body` and returns `OutOfCoveredRange` for any other; each window's port is built with `window.body`.
  - `'the table holds the three published windows'`: bodies, days, in the order Venus, Mercury (April), Mercury (August).
  - `'stations anywhere inside the published days match'`: for each window, all nine combinations of 00:00, 12:00 and 23:59 for the retrograde station on its day and the direct station on its day: no mismatches; `(asserted, retrograde)` is `(102, 42)`, `(83, 23)`, `(82, 22)`.
  - `'a station one day early or late is reported'`: for each window, four ports: retrograde station at `retrogradeDay − 1 day 06:00` and `+ 1 day 18:00`; direct station at `directDay − 1 day 06:00` and `+ 1 day 18:00` (the other station at 12:00 of its day). Each gives exactly 1 mismatch, whose line contains the `toIso8601String()` of the neighbouring day at 12:00 UTC (for example `2023-07-22T12:00:00.000Z`).
  - `'a port that only ever answers direct fails'`: Venus, speed always `1.0`: 42 mismatches.
  - `'a port failure is a mismatch'`: Venus with the failure flag: 102 mismatches.
- [ ] **Step 2:** In `apps/astro_mobile`: `flutter test test/retrograde/retrograde_windows_test.dart`. Expected: compile failure, the support file does not exist.
- [ ] **Step 3:** Implement the support file to the interfaces and rules above.
- [ ] **Step 4:** Same command. Expected: 5 tests pass.
- [ ] **Step 5: Commit** `test(ZOD-TST-003): judge retrograde marking against a published table (T-EPH-3)`.

---

### Task 4: The device test, host verification and mutation proof

**Files:** Create `apps/astro_mobile/integration_test/retrograde_marking_test.dart`.

**Interfaces:** Consumes `publishedRetrogradeWindows`, `judgeRetrogradeWindow`, `installTestSwissData` (`support/swiss_data.dart`), and the production port `SupportedRangeEphemeris(SwissEphemeris(source: NativeSwissCalculationSource(binding)))`, set up as `integration_test/crossing_query_test.dart` does.

- [ ] **Step 1: Write the device test.** The header comment names T-EPH-3, the phone-only decision of 2026-11-30 (this task's design), the no-data-loss procedure (CRS-002 design section 9) and that CI does not run it. Four tests:
  - One per window, named with the body and `retrogradeDay`: judge it, print `RETRO <body> <retrogradeDay>: <asserted> samples, <retrograde> retrograde, <n> mismatches` (with `// ignore: avoid_print`), expect `mismatches` empty and the counts of Task 3 (written as literals per window).
  - `'the node is mean retrograde on the real port'`: position of `Body.node` at 2023-08-01T12:00Z is `EphemerisSuccess`, and `motionOf` gives `BodyMotion.meanRetrograde`.
- [ ] **Step 2:** From the root: `dart run melos run lint` exit 0 (analyzes `integration_test/`); `dart run melos run test` exit 0. Record counts and the head.
- [ ] **Step 3: Mutation proof** (one at a time; run the named tests, expect failure, restore, rerun green; record each in the commit message):

| Mutant | Must fail |
|---|---|
| M1 `motionOf`: `speed < 0` → `speed <= 0` | `body_motion_test.dart` |
| M2 `motionOf`: `speed < 0` → `speed > 0` | `body_motion_test.dart` and `retrograde_windows_test.dart` |
| M3 `motionOf`: node check removed | `body_motion_test.dart` |
| M4 `motionOf`: always `direct` for physical bodies | `retrograde_windows_test.dart` |
| M5 minute: `.floor()` → `.round()` | both position test files |
| M6 minute: the `minute--` line removed | the `0.016666666666666666` and `0.15` cases and the exact sweep |
| M7 `normalizeDegrees` removed from the factory | the `360.0` and `-10` cases |
| M8 `degreeMinute`: padding removed | the text test |
| M9 judgement: station days asserted as direct | `retrograde_windows_test.dart` (counts) |

- [ ] **Step 4:** `git status --short` shows no mutant left; `git diff --stat main..HEAD -- ":(glob)**/lib/**"` lists only the three `astro_core` files.
- [ ] **Step 5: Commit** `test(ZOD-TST-003): run T-EPH-3 against the Swiss Ephemeris on a device`.

---

### Task 5: Independent review

- [ ] One fresh reviewer reviews the implementation, every code and test change in `main..HEAD`: correctness, spec and task criteria, test strength. Fix Critical and Important findings test-first, rerun Task 4 step 2, and record the reviewed head.

---

### Task 6: The phone run

Needs the owner: the phone connected and awake with the app in front (a few minutes), and the installed `com.zodiann.app.devicetest` (the ZOD-TST-007 build) removed by the owner.

- [ ] **Step 1:** Follow the ZOD-CRS-002 design, section 9 "Phone testing: no data loss", steps 1 to 10, exactly. Build from `apps/astro_mobile`: `flutter build apk --debug --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/retrograde_marking_test.dart`; require package id `com.zodiann.app.devicetest`.
- [ ] **Step 2:** Section 9 step 4 stops while the old test app is present: ask the owner to remove it on the phone, wait, confirm it is absent for every user. Record the facts of `com.zodiann.app` (absent counts as a fact). No `adb uninstall`.
- [ ] **Step 3:** Install and start as section 9 steps 5 and 6 (`-d <device id>` in documents). Before `am start`, tell the owner to keep the screen on. Directly after it, read the process id with `adb -s <device id> shell pidof com.zodiann.app.devicetest`, and stream `adb -s <device id> logcat -v time --pid=<pid>` to a file in the session scratchpad (never committed).
- [ ] **Step 4:** Pass: `All tests passed!` with 4 tests and three `RETRO` lines reading `102 samples, 42 retrograde, 0 mismatches`, `83 samples, 23 retrograde, 0 mismatches`, `82 samples, 22 retrograde, 0 mismatches`. Confirm the facts of `com.zodiann.app` are unchanged. Record the device model, Android version, ABI and head.
- [ ] **Step 5:** On anything else: a sleeping phone or cut-off log is no result (ask for a rerun). A mismatch is investigated with superpowers:systematic-debugging and reported to the owner. **The published days, margins and counts are not changed to make the run pass.** Without a passing run both tasks are recorded **In Progress**.

---

### Task 7: Documents and pull request

| Document | Change |
|---|---|
| ZOD-EPH-005 task file | After a passing phone run: **Done**, tick the three criteria. Notes: API names, grouping decision, evidence, limits |
| ZOD-TST-003 task file | After a passing phone run: **Done**, tick both criteria. Criterion 1 evidence is mutants M2 and M4 on the host (the same judgement runs on the phone); criterion 2 is the three windows |
| `docs/development/TASKS.md` | Both statuses |
| ZOD-WHL-004 task file | Note: the label is `ZodiacPosition.fromLongitude(l).degree` |
| ZOD-WHL-006 task file | Note: draw ℞ only for `BodyMotion.retrograde`, never for `meanRetrograde` |
| ZOD-WHL-009 task file | Note: readout and chips use `ZodiacPosition` and `degreeMinute`; check the string in the Hebrew layout |
| ZOD-WHL-018 task file | Note: same; the three motion labels map from `BodyMotion` and are localized there |
| ZOD-WHL-021, ZOD-XLS-013 task files | Note: a row's sign and degree come from `Crossing.degree`, not from splitting the longitude at the crossing moment, which can sit just below the degree |
| ZOD-TST-017 task file, Notes | T-EPH-3's comparison with the published table runs only on a phone (`apps/astro_mobile/integration_test/retrograde_marking_test.dart`), so it cannot block a pull request; CI runs only the classifier tests and the judgement against a stand-in port. This departs from the specification's "Automated tests in the pipeline" (all unit tests run on every change; owner decision, 2026-11-30). Criterion 1 there must settle how Gate 1 treats the test |
| `docs/PROGRESS.md` | Project Status, Completed Tasks, Current Task, Next Recommended Task, Blockers (the installed test app is now this build), Technical Decisions (grouping; phone-only T-EPH-3 and its departure from the specification; design items 1 to 7), Verification, Git State. Architecture Conventions, new "Positions and motion": use `motionOf` and `ZodiacPosition`, never `speed < 0` for a mark or `% 30` / a floored minute in UI or export code; rerun `retrograde_marking_test.dart` after a change to `motionOf`, the Swiss adapter, its data files, the vendored library or the time conversion |

- [ ] **Step 1:** Apply the table; no requirement or criterion text is rewritten. Without a passing phone run: both task files and `TASKS.md` say **In Progress**, nothing is ticked, `PROGRESS.md` records what ran and what is open, and the hand-off notes, the ZOD-TST-017 note and the departure in Technical Decisions are still written. In that case neither task is added to Completed Tasks, and Blockers names whichever test app is actually installed.
- [ ] **Step 2:** `git status --short`, `git diff --stat`; stage only this task's files; commit `docs(ZOD-EPH-005): record verification and hand-offs`.
- [ ] **Step 3:** Search `git log -p origin/main..HEAD` for device identifiers and other personal data; stop if any is found. Then `git push -u origin task/ZOD-EPH-005-ZOD-TST-003-retrograde-position-format`; `gh pr create` into `main`. Never push `backup/ZOD-CRS-001-unpublished`. Do not merge.
- [ ] **Step 4:** Add the PR link to PROGRESS Git State, commit `docs(ZOD-EPH-005): record PR link`, scan again as in step 3, push.

---

## Acceptance map

| Criterion | Evidence |
|---|---|
| EPH-005.1 T-EPH-3 passes against a published window | Task 6 (real port), Task 3 (judgement) |
| EPH-005.2 minute floored, shown with a .99 fraction | Task 2: `14 + 32.99 / 60`, `29 + 59.99 / 60`; M5 |
| EPH-005.3 exact at 0° and 29°59′ | Task 2: all twelve edges, both sides; exact sweep |
| TST-003.1 fails if detection is broken or inverted | Task 4: M2, M4 |
| TST-003.2 a full direct → retrograde → direct cycle | Tasks 3 and 6: three windows with 30 days either side |

## Execution

Sequential, in this session (superpowers:executing-plans): the tasks share one new interface and depend on each other in order. No subagents except the independent whole-branch reviewer (Task 5).

## Risks

- A published day and the adapter could disagree near a station. The one-day margin allows for any time zone; a mismatch is reported, not adjusted away.
- The phone run needs the owner to remove the installed test app.
- Limits: station days are checked to a day, not a time; CI does not run the real ephemeris; iOS is not verified.

## Plan review

**Round 1 (commit `58c8add`): needs user decision.** No Critical finding.

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| D1 | Decision | The real-ephemeris T-EPH-3 runs only on a phone, against the specification's pipeline rule | Owner: phone only; recorded as a departure |
| I1 | Important | Android tools not on `PATH`; pinned SDK must come first | Applied |
| I2 | Important | Commits without a lint gate | Applied |
| I3 | Important | No ZOD-TST-017 note or recorded departure | Applied |
| I4 | Important | No device-identifier scan before pushing | Applied |
| I5 | Important | Mismatch line format ambiguous | Applied |
| M1 to M9 | Minor | Log capture, print ignore, test combinations, stand-in body check, doc wording, source wording, text test, incomplete-run records, approval history in the design | Applied |

**Round 2 (range `58c8add..7962c69`): approve.** No Critical or Important finding.

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| M1 | Minor | Device test header cited the wrong source for the phone-only rule | Applied |
| M2 | Minor | The design overstated what a CI replay would cover | Applied |
| M3 | Minor | Records for an incomplete run could list tasks as completed | Applied |

The reviewer re-derived the table values and sample counts, ran the minute
algorithm against exact arithmetic, and checked the six station days on the
SkyEye pages and against JPL Horizons (all six stations are at least 13 hours from
the nearest asserted sample). Nothing is open.
