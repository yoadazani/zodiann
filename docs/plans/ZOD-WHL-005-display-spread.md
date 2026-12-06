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
- Run `flutter` and `dart` through the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin`; the FVM launcher swallows exit codes). One package at a time; after an interruption rerun only what is left.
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
- Modify: `packages/feature_wheel/lib/src/geometry/wheel_proportions.dart` (add the constants and field), `packages/feature_wheel/lib/feature_wheel.dart` (export `body_spread.dart`)
- Test: `packages/feature_wheel/test/geometry/wheel_proportions_test.dart` (existing; add the two assertions)

**Interfaces:**
- Produces: `Map<Body, double> spreadBodyLongitudes(Map<Body, double> longitudes, {required double separation})`: the displayed longitude of each body, in `[0, 360)`, keys as given. `WheelProportions.desktopSpreadSeparation` (`double`, 11), `WheelProportions.compactSpreadSeparation` (`double`, 16), and `WheelProportions.spreadSeparation` (`final double`), 11 in `desktop`, 16 in `compact`.
- Consumes: `Body` from `astro_core`; `normalizeDegrees` is not needed (the kit's own `% 360`).

- [ ] **Step 1: Write the failing tests** in `body_spread_test.dart`. Include a private copy of `kit.js` `spreadDisplay` as an independent oracle (as the fidelity test has today) and assert:
  - `kit data` the 11 `BODIES` longitudes (`227.05, 228.69, 216.20, 202.80, 138.45, 143.60, 3.74, 61.97, 359.69, 302.87, 326.32`): equals the oracle exactly for separation 11 and for 16.
  - `a cluster of four spreads` (Venus, Mercury, Sun, Moon of the kit data, 11): every cyclic gap between displayed longitudes is `>= 11`.
  - `far bodies are untouched`: Mars and Jupiter at 138.45/143.60 with 11 gives 138.45 and 143.60 unchanged? No: they are 5.15° apart, so they move; use Mars 138.45 and Pluto 302.87: `identical` to the input.
  - `across 0°`: Saturn 3.74 and Neptune 359.69 at 16 gives two values in `[0, 360)` whose cyclic gap is `>= 16`.
  - `equal longitudes`: two bodies at 100.0, and three at 100.0: all distinct, cyclic gap `>= separation`, and the same result on a second call.
  - `edge of the threshold`: gap exactly 11.0 is unmoved; gap 10.99 is moved.
  - `degenerate input`: empty map and a one-body map return equal maps unchanged.
  - `crowding`: all eleven bodies within 20° terminate, every value is finite and in `[0, 360)`.
  - `random sets`: 200 seeded random subsets of up to 11 bodies: output keys equal input keys, values finite, in range, and (separation 11, then 16) every cyclic gap `>= separation` (the loop exits only when nothing moves; if some seed fails to converge in 400 passes, record the seed and ask before relaxing the assertion).
  - And in `wheel_proportions_test.dart`: `desktop.spreadSeparation == 11`, `compact.spreadSeparation == 16`, and the two constants are different named values.
- [ ] **Step 2: Run** `PINNED test test/canvas/body_spread_test.dart test/geometry/wheel_proportions_test.dart` in `packages/feature_wheel`. Expected: FAIL (compile error: `spreadBodyLongitudes` and `spreadSeparation` undefined).
- [ ] **Step 3: Implement** `spreadBodyLongitudes` as D1-D3: build items `(body, longitude)`, return a copy when `length < 2`, loop up to 400 passes sorting by displayed longitude then `Body.index`, push as the kit does, return a map keyed by body. Doc comment states the kit origin, the Sun/Moon swap on the compact wheel (D5) and that only displayed values are outputs. Add the proportions constants (doc-commented: WH-4 and D6 pending approval) and the `spreadSeparation` field to the constructor, `desktop` and `compact`.
- [ ] **Step 4: Run** the two test files again. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-005): spread close bodies apart on the wheel`.

### Task 2: Wire the markers and the screen

**Files:**
- Modify: `packages/feature_wheel/lib/src/time/wheel_positions.dart` (`wheelMarkers`), `packages/feature_wheel/lib/src/wheel_screen.dart`
- Test: `packages/feature_wheel/test/time/wheel_positions_test.dart`, `packages/feature_wheel/test/wheel_screen_test.dart`

**Interfaces:**
- Consumes: `spreadBodyLongitudes`, `WheelProportions.spreadSeparation` (Task 1).
- Produces: `List<BodyMarker> wheelMarkers(Map<Body, double> longitudes, {required double separation})`, in `Body` order; `longitude` is the true value, `displayLongitude` the spread value.

- [ ] **Step 1: Write the failing tests.** `wheel_positions_test.dart`: update the existing `markers are in Body order at the true longitude` call with `separation: 11` (its `FakePort` bodies are far apart: `displayLongitude == longitude` still holds); add `close bodies: longitude is untouched, displayLongitude moves` (Sun 100, Moon 102, separation 11: `longitude` 100 and 102, displayed gap `>= 11`). `wheel_screen_test.dart`: with a port putting Sun and Moon 2° apart, find the `BodyMarkersLayer` in the painter's layers at a desktop width and at a phone width and assert the displayed gap is `>= 11` and `>= 16` respectively while the markers' `longitude` values are the port's.
- [ ] **Step 2: Run** both files. Expected: FAIL (`separation` is not a parameter; the screen does not spread).
- [ ] **Step 3: Implement** the new `wheelMarkers` signature and have `_refresh` in `WheelScreen` take the proportions' `spreadSeparation`; the layers are rebuilt when the results change or when the breakpoint changes the separation (store the separation used and compare).
- [ ] **Step 4: Run** both files and `test/wheel_screen_test.dart` regressions. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-005): spread the markers on the wheel screen`.

### Task 3: Fidelity and legibility

**Files:**
- Modify: `packages/feature_wheel/test/canvas/body_markers_fidelity_test.dart` (replace the private `_kitSpread` copy with `spreadBodyLongitudes`; keep the oracle in Task 1's test), `packages/feature_wheel/test/fixtures/body_markers/README.md` (the spread is now the app's)
- Test: `packages/feature_wheel/test/canvas/body_spread_legibility_test.dart` (new)

- [ ] **Step 1: Write the failing test** `body_spread_legibility_test.dart`: for each of `WheelProportions.desktop` and `compact`, take the kit data, spread with that table's separation, place each disc centre at `bodyDiscRadiusAt` on the ring using `WheelGeometry.offsetOf`, and assert every pair of discs is `>= 2 * bodyDiscRadius` apart (non-overlapping), and that `BodyMarker.longitude` is unchanged. This is the acceptance criterion 1 and 2 check in pixels, not degrees.
- [ ] **Step 2: Run** it. Expected: PASS once Task 1 exists, so confirm its red state by first asserting a deliberately smaller separation (5°) fails the overlap check, then restore (state the check in the commit message).
- [ ] **Step 3: Switch** the fidelity test to the app function and run it. Expected: PASS with unchanged ceilings (same displaced longitudes as before, because D1 is an exact port); any difference is a defect in Task 1.
- [ ] **Step 4: Commit** `test(ZOD-WHL-005): check the spread against the kit's render and the disc geometry`.

### Task 4: Verify and record

- [ ] **Step 1:** Run, one package at a time: `PINNED test` in `packages/feature_wheel`; `dart test test/architecture` from the root; `dart run melos run lint`; `dart format --set-exit-if-changed` on the changed files. Record exit codes and counts only. Expected: all exit 0.
- [ ] **Step 2: Review** the whole branch with `requesting-code-review` (fresh reviewer); resolve Important findings test-first.
- [ ] **Step 3: Documentation.** Task file: tick criteria with their evidence; criterion 3 notes "wired for compact; D6 approval pending". Update `TASKS.md`, `docs/PROGRESS.md` (plan path, decisions D1-D7, verification with commands and head commit, Git state), ZOD-WHL-024's note (the 16° is already applied by the proportions; it must not re-apply it) and the WHL-004 fixtures README. Do not record approval history in docs.
- [ ] **Step 4:** commit, push, open the PR, record the PR link (workflow section 8).

## Plan review

(to be filled by the plan-reviewer cycle)
