# ZOD-WHL-005 The body display-spread: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Push the displayed glyph discs of close bodies apart (WH-4), at 11° on the desktop wheel and 16° on the compact wheel, while every true position stays where it is.

**Architecture:** One pure function, `spreadBodyLongitudes`, in `feature_wheel`, a port of the kit's relaxation (`kit.js` `spreadDisplay`). `wheelMarkers` calls it and sets `BodyMarker.displayLongitude`; `BodyMarkersLayer` is not changed (the WHL-004 seam). The separation is a degree value carried by `WheelProportions`, so it is chosen by the same desktop/compact switch `WheelScreen` already makes.

**Tech Stack:** Dart / Flutter, `astro_core` (`Body`), `feature_wheel` only.

**Spec:** `assets/zodiann-specification.md` WH-4; `design-reference/zodiann/DESIGN_DECISIONS.md` D6; `design-reference/zodiann/_source/kit.js` `spreadDisplay` (lines 282-294) and `wheelSVG` `sz.sep` (line 300); `screens/01-zodiac-wheel_desktop_en_dark.png` (the Moon/Sun/Mercury/Venus cluster); task file `docs/development/zodiac-wheel/ZOD-WHL-005-...md`.

## Decisions

- **D1. The kit's algorithm, ported exactly.** The kit is the visual reference and the WHL-004 fidelity references (Chrome renderings) were made with it; porting it exactly lets those references check the app's function directly. Same loop: sort by displayed longitude, for each cyclic neighbour pair closer than the separation push both by `(separation - gap) / 2 + 0.01`, repeat until nothing moves, at most 400 passes. Pairs wrap across 360°.
- **D2. Deterministic where the kit is not.** JS `sort` is stable; Dart's is not. Ties (equal displayed longitude) break by `Body` index, so identical longitudes give one answer. Fewer than two bodies return unchanged (the kit's wrap pair would otherwise push a lone body against itself and drift it by rounding).
- **D3. Untouched bodies keep their longitude bit for bit.** A body no neighbour pushes has `displayLongitude == longitude`. Only a pushed body's value is derived, so the true position is never an output of the spread.
- **D4. Separation lives on `WheelProportions`** as `spreadSeparation` (degrees), with two named, documented constants `WheelProportions.desktopSpreadSeparation = 11` (WH-4) and `WheelProportions.compactSpreadSeparation = 16` (D6, **pending owner approval**), mirroring the kit's `sz.sep`. `WheelScreen` already picks the proportions at 1100, so desktop and compact use their own value with no new switch.
- **D5. Order can change on the compact wheel (open item for the owner).** With the kit's algorithm and the kit's sample positions the compact spread swaps the Sun and Moon discs and crosses their connectors (documented in `fixtures/body_markers/README.md`). Recommended: keep it (D1; the task asks to match the reference's approach; the compact references already encode it), and state it in the code and the task file. Alternative if the owner prefers: an order-preserving variant that never crosses connectors, at the cost of no longer matching the kit's compact render.
- **D6. Compact wiring is in this task (open item for the owner).** The task file and ZOD-WHL-024 both say the 16° applies "in compact mode"; because the compact proportions already exist, wiring is one value, so this task wires it and ZOD-WHL-024's note is updated. The cost is that 16° ships before D6 is approved. Alternative: wire only desktop here and leave 16° as the unused constant until ZOD-WHL-024. Recommended: wire both; changing one constant undoes it.
- **D7. Not in scope:** ℞ (WHL-006), aspect chords (WHL-007), labels avoiding each other beyond what the disc spread gives, the compact drawing's other sizes (WHL-024), any change to `BodyMarkersLayer`.

## Global Constraints

- TDD per task: a failing test first, run it, see it fail for the expected reason.
- No new dependency; no change to `BodyMarkersLayer` or to `astro_core`.
- Run `flutter` and `dart` through the pinned SDK by path (the FVM launcher swallows exit codes). `FLUTTER=$HOME/fvm/versions/3.50.0/bin/flutter`, `DART=$HOME/fvm/versions/3.50.0/bin/dart`, with that `bin` folder on `PATH` for nested Melos calls. Package tests: `cd packages/feature_wheel && $FLUTTER test <files>`. One package at a time; after an interruption rerun only what is left.
- Spread inputs are finite longitudes in `[0, 360)` (the port's output). The function does not normalise: a body no neighbour pushes is returned bit for bit (D3).
- Names in the barrel (`feature_wheel.dart`) are specific.
- Commits: `type(ZOD-WHL-005): summary`, with the attribution trailer the environment requires.
- Public repo: no device identifiers in any file.

## Review Focus

- A cluster across 0°/360° (Saturn 3.74 and Neptune 359.69 in the kit's data): they spread over the wrap and stay within `[0, 360)`.
- Two bodies at exactly the same longitude, and three at the same longitude: distinct, deterministic discs.
- Fewer than two bodies, and an empty map: unchanged, no loop.
- Bodies absent from the map (a failed position): the rest still spread; the missing body has no marker.
- All eleven bodies within one sign: terminates in at most 400 passes and the result is finite and in range.
- A body just outside the threshold (gap 11.0°, 10.99°): not moved / moved.

## Tasks

### Task 1: The spread function

**Files:**
- Create: `packages/feature_wheel/lib/src/canvas/body_spread.dart`
- Create: `packages/feature_wheel/test/canvas/body_spread_test.dart`
- Modify: `packages/feature_wheel/lib/src/geometry/wheel_proportions.dart` (add the constants and field; add the field to `operator ==` and `hashCode`), `packages/feature_wheel/lib/feature_wheel.dart` (export `body_spread.dart`)
- Test: `packages/feature_wheel/test/geometry/wheel_proportions_test.dart` (existing: the `WheelProportions(...)` test helper near line 151 passes `spreadSeparation: spreadSeparation ?? base.spreadSeparation`; add the assertions below)

**Interfaces:**
- Produces: `Map<Body, double> spreadBodyLongitudes(Map<Body, double> longitudes, {required double separation})`: the displayed longitude of each body, in `[0, 360)`, keys as given. `WheelProportions.desktopSpreadSeparation` (`double`, 11), `WheelProportions.compactSpreadSeparation` (`double`, 16), and `WheelProportions.spreadSeparation` (`final double`), 11 in `desktop`, 16 in `compact`.
- Consumes: `Body` from `astro_core`; `normalizeDegrees` is not needed (the kit's own `% 360`).

- [ ] **Step 1: Write the failing tests** in `body_spread_test.dart`. Include a private copy of `kit.js` `spreadDisplay` as an independent oracle (as the fidelity test has today) and assert:
  - `kit data` the 11 `BODIES` longitudes in `Body` order (Sun 227.05, Moon 228.69, Mercury 216.20, Venus 202.80, Mars 138.45, Jupiter 143.60, Saturn 3.74, Uranus 61.97, Neptune 359.69, Pluto 302.87, Node 326.32): equals the private oracle exactly for separation 11 and 16 (the oracle is a copy, so it proves the typing; the Chrome renders in Task 3 are the independent check), **and** equals these pinned literals, derived with the kit algorithm (ties by index): separation 11 `[224.195, 235.19595703125, 213.175, 202.17404296875, 135.515, 146.535, 7.225, 61.97, 356.205, 302.87, 326.32]`; separation 16 `[242.69915649414065, 226.695, 210.675, 194.67084350585947, 133.015, 149.035, 9.725, 61.97, 353.705, 302.87, 326.32]` (compare with `closeTo(.., 1e-9)`; at 16 the Sun and Moon swap order, D5).
  - `a cluster of four spreads` (Sun 227.05, Moon 228.69, Mercury 216.20, Venus 202.80 only, 11): every cyclic gap between displayed longitudes is `>= 11`.
  - `far bodies are untouched`: Mars 138.45 and Pluto 302.87 alone with 11 come back `identical` to the input.
  - `across 0°`: Saturn 3.74 and Neptune 359.69 at 16 gives two values in `[0, 360)` whose cyclic gap is `>= 16`.
  - `equal longitudes`: two bodies at 100.0, and three at 100.0: all distinct, cyclic gap `>= separation`, and the same result on a second call.
  - `edge of the threshold`: gap exactly 11.0 is unmoved; gap 10.99 is moved.
  - `degenerate input`: empty map and a one-body map return equal maps unchanged.
  - `a non-finite longitude`: the call terminates (no hang), and `BodyMarker(body, double.nan, displayLongitude: ...)` still throws `ArgumentError` (the marker is the guard, as today).
  - `crowding`: all eleven bodies within 20° terminate, every value is finite and in `[0, 360)`.
  - `random sets`: 200 subsets of up to 11 bodies from `Random(5)` (half crowded into a 25° window): output keys equal input keys, values finite and in `[0, 360)`, and (separation 11, then 16) every cyclic gap `>= separation`, a plain `>=` (the loop exits only on a pass where nothing moves, so the gap assertion also proves convergence within 400 passes; a simulation of 20,000 subsets all converged, worst 165 passes).
  - And in `wheel_proportions_test.dart`: `desktop.spreadSeparation == 11`, `compact.spreadSeparation == 16`, the two constants are different named values, and `spreadSeparation takes part in equality and hash` (the pattern of the existing test near line 198).
- [ ] **Step 2: Run** `cd packages/feature_wheel && $FLUTTER test test/canvas/body_spread_test.dart test/geometry/wheel_proportions_test.dart`. Expected: FAIL (compile error: `spreadBodyLongitudes` and `spreadSeparation` undefined).
- [ ] **Step 3: Implement** `spreadBodyLongitudes` as D1-D3: build items `(body, longitude)`, return a copy when `length < 2`, loop up to 400 passes sorting by displayed longitude then `Body.index`, push as the kit does, return a map keyed by body. Doc comment states the kit origin, the Sun/Moon swap on the compact wheel (D5), that only displayed values are outputs, and the precondition (finite, in `[0, 360)`). Add the proportions constants (doc-commented: WH-4 and D6 pending approval) and the `spreadSeparation` field to the constructor, `desktop` and `compact`.
- [ ] **Step 4: Run** the two test files again. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-005): spread close bodies apart on the wheel`.

### Task 2: Wire the markers and the screen

**Files:**
- Modify: `packages/feature_wheel/lib/src/time/wheel_positions.dart` (`wheelMarkers`), `packages/feature_wheel/lib/src/wheel_screen.dart`
- Modify (test support): `packages/feature_wheel/test/support/fake_port.dart` (an optional `longitudes: Map<Body, double>` override of the default `index * 10 + day` longitudes, speed unchanged)
- Test: `packages/feature_wheel/test/time/wheel_positions_test.dart`, `packages/feature_wheel/test/wheel_screen_test.dart`

**Interfaces:**
- Consumes: `spreadBodyLongitudes`, `WheelProportions.spreadSeparation` (Task 1).
- Produces: `List<BodyMarker> wheelMarkers(Map<Body, double> longitudes, {required double separation})`, in `Body` order; `longitude` is the true value, `displayLongitude` the spread value.

- [ ] **Step 1: Write the failing tests.** `wheel_positions_test.dart`: `FakePort` bodies are 10° apart (`index * 10 + day`), so with separation 11 they spread. The existing `markers are in Body order at the true longitude` test keeps its Body-order and true-longitude assertions (call with `separation: 11`) and replaces `displayLongitude == longitude` with: every cyclic displayed gap `>= 11`. Add `close bodies: longitude is untouched, displayLongitude moves` (explicit map Sun 100, Moon 102, separation 11: `longitude` 100 and 102, displayed gap `>= 11`) and `far-apart bodies stay identical` (explicit map Mars 138.45, Pluto 302.87: `displayLongitude == longitude`). `wheel_screen_test.dart` (reuse `pumpWheelScreen` and its size parameter, lines 31-35): with `FakePort(longitudes: {Body.sun: 100, Body.moon: 102, ...})` find the `BodyMarkersLayer` in the painter's layers at a desktop width and at a phone width and assert the displayed gap is `>= 11` and `>= 16` respectively while the markers' `longitude` values are the port's; extend the existing `resizing across 1100` test (line 103) so the same pumped screen re-spreads (gap from `>= 11` to `>= 16`) with the port call count unchanged.
- [ ] **Step 2: Run** `cd packages/feature_wheel && $FLUTTER test test/time/wheel_positions_test.dart test/wheel_screen_test.dart`. Expected: FAIL (`separation` is not a parameter; the screen does not spread).
- [ ] **Step 3: Implement** the new `wheelMarkers` signature. In `WheelScreen.build` compute `proportions` first, then call `_refresh(results, proportions.spreadSeparation)`; `_refresh` stores the separation used, and its early return becomes `identical(results, _results) && separation == _separation` (the cache returns the same map across a resize, so without this the markers would not re-spread at 1100). `_separation` is a nullable `double?`, so no default value can skip a rebuild. In `FakePort` the default longitudes stay `normalizeDegrees(index * 10 + day)`, so the override cannot change existing tests.
- [ ] **Step 4: Run** the same command plus `test/wheel_screen_test.dart` regressions. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-005): spread the markers on the wheel screen`.

### Task 3: Fidelity and legibility

**Files:**
- Modify: `packages/feature_wheel/test/canvas/body_markers_fidelity_test.dart` (replace the private `_kitSpread` copy with `spreadBodyLongitudes`; keep the oracle in Task 1's test), `packages/feature_wheel/test/fixtures/body_markers/README.md` (the spread is now the app's)
- Test: `packages/feature_wheel/test/canvas/body_spread_legibility_test.dart` (new)

- [ ] **Step 1: Write the failing test** `body_spread_legibility_test.dart`: for each of `WheelProportions.desktop` and `compact`, take the kit data, spread with that table's separation, place each disc centre at `bodyDiscRadiusAt` on the ring using `WheelGeometry.offsetOf`, and assert every pair of discs is `>= 2 * bodyDiscRadius` apart (non-overlapping), and that `BodyMarker.longitude` is unchanged. This is the acceptance criterion 1 and 2 check in pixels, not degrees.
  Add a committed mutation test in the same file, so the assertion is shown able to fail: with separation 5 the kit data gives at least one pair of disc centres closer than `2 * bodyDiscRadius` (desktop, pixel figures at R = 300: 2·192·sin(2.5°) = 16.7 < 28; the test itself compares `2 * bodyDiscRadius` through the geometry). The result is recorded in PROGRESS, not in a commit message.
- [ ] **Step 2: Run** `cd packages/feature_wheel && $FLUTTER test test/canvas/body_spread_legibility_test.dart`. It cannot be red against Task 1's code; the mutation test is the proof the check can fail. Expected: PASS.
- [ ] **Step 3: Switch** the fidelity test to the app function (convert the returned map back with `shown[body.index]`; all 11 bodies are present), update the stale comment at lines 78-79, and run `$FLUTTER test test/canvas/body_markers_fidelity_test.dart`. Expected: PASS with unchanged ceilings (same displaced longitudes as before, because D1 is an exact port); any difference is a defect in Task 1.
- [ ] **Step 4: Commit** `test(ZOD-WHL-005): check the spread against the kit's render and the disc geometry`.

### Task 4: Verify and record

- [ ] **Step 1:** Run, one package at a time: `cd packages/feature_wheel && $FLUTTER test`; from the root `$DART test test/architecture`, `$DART run melos run lint`, and `$DART format --set-exit-if-changed <the changed .dart files, listed explicitly>`. Record exit codes and counts only. Expected: all exit 0.
- [ ] **Step 2: Review** the whole branch with `requesting-code-review` (fresh reviewer); resolve Important findings test-first.
- [ ] **Step 3: Documentation.** Task file: tick criteria with their evidence; criterion 3 notes "wired for compact; D6 approval pending". Update `TASKS.md`, `docs/PROGRESS.md` (plan path, decisions D1-D7, verification with commands and head commit, Git state), ZOD-WHL-024's task file (lines 19 and 42: the 16° is already applied by the proportions; it must not re-apply it; if the owner picks D6 option b, say instead that 024 wires it), the `TASKS.md` D6 row (line 469) and the WHL-004 fixtures README. Do not record approval history in docs.
- [ ] **Step 4:** commit, push, open the PR, record the PR link (workflow section 8).

## Plan review

### Round 1 (comprehensive)

Verdict: needs user decision (D5, D6) plus one Critical and several Important corrections; the algorithm and the numeric claims were re-derived against the kit and hold.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | `FakePort` bodies are 10° apart, so the existing `displayLongitude == longitude` assertion fails once spread | Applied: Task 2 Step 1 rewritten; far-apart case uses an explicit map |
| I1 | Important | New `WheelProportions` field breaks the test helper; `==`/`hashCode` not covered | Applied: Task 1 files and tests |
| I2 | Important | Screen test needs controllable longitudes | Applied: `FakePort(longitudes:)` override, in Task 2 files |
| I3 | Important | `_refresh` early return would skip re-spreading on a resize across 1100 | Applied: separation compared in the early return; resize test |
| I4 | Important | Garbled "far bodies" bullet; sets not pinned | Applied |
| I5 | Important | `PINNED` and test commands undefined | Applied: explicit `$FLUTTER` / `$DART` commands |
| I6 | Important | Task 3 had no real red; evidence in a commit message | Applied: committed mutation test, result recorded in PROGRESS |
| I7 | Important | Input preconditions unstated; NaN | Applied: precondition in Global Constraints and doc comment; non-finite test |
| M1 | Minor | Oracle is a copy | Applied: pinned literals added, oracle's limit stated |
| M2 | Minor | Random-set seed and tolerance | Applied: `Random(5)`, plain `>=` |
| M3 | Minor | Stale fidelity-test comment; index conversion | Applied: Task 3 Step 3 |
| M4 | Minor | Name the files to update in Task 4 | Applied |

Open items for the owner: **D5** (Sun/Moon swap on the compact wheel) and **D6** (wire 16° here or in ZOD-WHL-024).

### Round 2 (focused on the revision)

Verdict: needs user decision (D5, D6 unchanged); no Critical or Important findings. C1, I1 to I7 and M1 to M4 confirmed resolved, with no stale wording left.

| ID | Severity | Finding | Done |
|---|---|---|---|
| M5 | Minor | Initial value of the stored separation in `_refresh` | Applied: nullable `double?` |
| M6 | Minor | Mutation test mixed pixel and fraction units | Applied: "pixel figures at R = 300" |
| M7 | Minor | `FakePort` default path must not change | Applied: stated in Task 2 Step 3 |

Open items for the owner: **D5** and **D6** (above).
