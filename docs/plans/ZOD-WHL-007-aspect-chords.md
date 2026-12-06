# ZOD-WHL-007 Aspect chords on the inner disc: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Draw one chord per detected aspect between the two bodies' **true** positions on the inner disc, 1.3 px at 90 % opacity, coloured by aspect type, never touching the node.

**Architecture:** Detection stays in `astro_core` (`findAspects`, ZOD-ASP-001); this task only adapts the wheel's position results to it and draws. A pure adapter `wheelAspectChords(results)` turns `Map<Body, EphemerisResult>` into a list of `AspectChord` (kind plus the two true longitudes). A new `AspectChordsLayer` paints them. `WheelPaintContext` gains `aspectColors` (the theme's `AspectColors`). `WheelScreen` inserts the layer after `InnerDiscLayer` and before `BodyMarkersLayer` (ZOD-WHL-004 note), so the true-position dots paint over the chord ends.

**Tech Stack:** Dart / Flutter; `astro_core` (`findAspects`, `Aspect`, `AspectKind`, `Body`); `shared_ui` (`AspectColors`); `feature_wheel` only.

**Spec:** `assets/zodiann-specification.md` WH-6 ("Aspects" table); task file `docs/development/zodiac-wheel/ZOD-WHL-007-render-aspect-chords-on-the-inner-disc.md` (notes from ZOD-ASP-001 and ZOD-WHL-004); `design-reference/zodiann/MASTER.md` §2.3 (aspect colours) and §7.2 "Aspect chords"; `design-reference/zodiann/_source/kit.js` `wheelSVG` (lines 325-329) and `kit.css` `.wheel .asp` (lines 315-318); `screens/01-zodiac-wheel_desktop_en_dark.png`.

## Decisions

- **D1. Detection is not recomputed.** The adapter builds a `Map<Body, EclipticPosition>` from the `EphemerisSuccess` results and calls `findAspects(positions)` with the default orbs. Chord order is `findAspects` order (pairs in `Body` order), which is the kit's pair order, so overlapping chords paint in the kit's order. The order was checked against `kit.js` lines 169-181: `Body` order without the node equals the kit's `BODIES` order. User orbs (ZOD-ASP-002) and a visible-bodies filter (settings) are out of scope. Hand-off, written now as a note in ZOD-ASP-002's task file: `wheelAspectChords` will gain an `orbs` parameter that ZOD-ASP-002 passes through to `findAspects`, and a visible-bodies filter must be applied to the positions before `findAspects`.
- **D2. Chord value type.** `AspectChord { Aspect aspect; double firstLongitude; double secondLongitude }` in `canvas/aspect_chord.dart`, const-constructible, with `==`/`hashCode` (the painter compares layers with `listEquals`). It carries true longitudes only: the spread (`BodyMarker.displayLongitude`) is never an input, so a chord cannot use a displayed position (criterion 1).
- **D3. The layer draws only what it is given.** `AspectChordsLayer(Iterable<AspectChord>)`, a `WheelLayer`. Each chord is one `drawLine` from `g.offsetOf(firstLongitude, p.innerDiscRadius, pointerLongitude: pointer)` to the same for the second, `StrokeCap.butt` (SVG default), colour `context.aspectColors.colorFor(kind)` with alpha `color.a * 0.9`, stroke `1.3` kit units: `g.radius / WheelProportions.referenceRadius * 1.3`, the pattern of `InnerDiscLayer`'s outline. The chord ends sit on the disc's rim (`rInner`), as the kit's do. No colour literal in the layer (ARCH-7).
- **D4. The node never touches a chord, by construction, proven by tests.** `findAspects` skips the node, and `Aspect`'s constructor throws for it, so an `AspectChord` (which holds an `Aspect`) cannot name it. The layer adds no node check: it would be unreachable and untestable. The task's "verify here too" is met by: the `wheelAspectChords` tests (node at 0 with the Sun at 0, node at 180 with the Sun at 0: no chord) and a screen test over a full eleven-body chart asserting no chord's `aspect.first` or `aspect.second` is `Body.node`.
- **D5. Failed positions are shown, not hidden.** A body whose position failed is absent from the map, and `findAspects` cannot tell. `WheelScreen` already names such bodies in `_PositionsUnavailable` (ZOD-WHL-014, D10). This task adds no new notice; a screen test proves the notice stays and chords are drawn only among the bodies that have positions. Task note for ZOD-WHL-025: the notice must stay wherever the wheel is placed.
- **D6. Context change.** `WheelPaintContext` and `WheelPainter` gain a required `aspectColors` field read from `Theme.extension<AspectColors>()` in `WheelCanvas` (the way `bodyColors` is). `shouldRepaint` compares it. The four test helpers that build a `WheelPaintContext` are updated. No other layer changes.
- **D7. Not in scope:** the aspect legend (ZOD-WHL-008), orb settings (ZOD-ASP-002), the compact drawing's other sizes (ZOD-WHL-024), ℞ (ZOD-WHL-006), any change to `astro_core`, `findAspects` or `AspectColors`.

## Global Constraints

- TDD per task: failing test first, run it, see it fail for the expected reason.
- No new dependency. `astro_core` and `shared_ui` unchanged.
- Run `flutter` and `dart` through the pinned SDK by path (the FVM launcher swallows exit codes): `FLUTTER=$HOME/fvm/versions/3.50.0/bin/flutter`, `DART=$HOME/fvm/versions/3.50.0/bin/dart`, with that `bin` folder on `PATH`. Package tests: `cd packages/feature_wheel && $FLUTTER test <files>`. One package at a time; after an interruption rerun only what is left.
- The wheel never mirrors (L-6): no text-direction branch in the layer.
- Names in the barrel (`feature_wheel.dart`) are specific.
- Commits: `type(ZOD-WHL-007): summary`, with the attribution trailer the environment requires.
- Public repo: no device identifiers in any file.
- Boundary tests use separations exact in doubles (the rule has no tolerance): longitudes that are whole or half degrees.

## Review Focus

- A pair exactly on an orb edge (Sun 0, Mars 8.0 conjunction; 64.0 sextile; 188.0 opposition): chord present; 0.5 beyond: absent. Compared by the screen, not only by `findAspects`.
- The node at the exact longitude of a body (conjunction) or of an opposition: no chord ends at it, and the other chords are unchanged.
- A body whose position failed: its notice stays and no chord names it; the remaining bodies still get chords.
- A close pair that the display-spread moves apart (Sun 227.05, Moon 228.69, as in the kit's sample): the chord ends are at the true longitudes, not at the displayed ones.
- The pointer rotated (any `pointerLongitude`) and the dark and light themes: chord ends follow the wheel's rotation and each theme's colours; zero chords (no aspects, or no results) paints nothing and does not throw.

## File Structure

- Create: `packages/feature_wheel/lib/src/canvas/aspect_chord.dart` (value type), `packages/feature_wheel/lib/src/canvas/aspect_chords_layer.dart` (layer)
- Modify: `lib/src/canvas/wheel_layer.dart` (context), `lib/src/canvas/wheel_painter.dart`, `lib/src/canvas/wheel_canvas.dart`, `lib/src/time/wheel_positions.dart` (`wheelAspectChords`), `lib/src/wheel_screen.dart`, `lib/feature_wheel.dart` (exports)
- Tests: `test/canvas/wheel_canvas_test.dart`, `test/support/wheel_harness.dart`, `test/canvas/aspect_chords_layer_test.dart`, `test/canvas/aspect_chords_fidelity_test.dart`, `test/time/wheel_positions_test.dart`, `test/wheel_screen_test.dart`; the four existing context helpers (`body_markers_layer_test.dart`, `degree_scale_layer_test.dart`, `pointer_layer_test.dart`, `sign_ring_layer_test.dart`)
- Tooling and fixtures: `tool/wheel/render_aspect_chord_references.dart`, `packages/feature_wheel/test/fixtures/aspect_chords/`

## Tasks

### Task 1: The context carries the aspect colours

**Files:** modify `wheel_layer.dart`, `wheel_painter.dart`, `wheel_canvas.dart`; the four test helpers listed above; `test/canvas/wheel_canvas_test.dart` (its `painter()` helper, which builds `WheelPainter`, takes an `aspectColors` parameter defaulting to graphite, as `bodyColors` does); `test/support/wheel_harness.dart` (its recording layer also records `aspectColors`).

**Interfaces:**
- Produces: `WheelPaintContext.aspectColors` (`AspectColors`, required), `WheelPainter.aspectColors` (required, in `shouldRepaint`).

- [ ] **Step 1: Write the failing test** in `test/canvas/wheel_canvas_test.dart`: a `WheelCanvas` pumped under `ZodiannTheme.graphite` and then `ZodiannTheme.porcelain` hands a layer (a recording test layer) a context whose `aspectColors` equals that theme's `AspectColors` extension; and `WheelPainter.shouldRepaint` is true when only `aspectColors` differs.
- [ ] **Step 2: Run** `cd packages/feature_wheel && $FLUTTER test test/canvas/wheel_canvas_test.dart`. Expected: FAIL (compile error, `aspectColors` undefined).
- [ ] **Step 3: Implement** the field in the three lib files and add `aspectColors: theme.extension<AspectColors>()!` to the four existing helpers.
- [ ] **Step 4: Run** the whole `test/canvas` folder. Expected: PASS (no behaviour change).
- [ ] **Step 5: Commit** `refactor(ZOD-WHL-007): hand the aspect colours to the wheel layers`.

### Task 2: The chord adapter

**Files:** create `canvas/aspect_chord.dart`; modify `time/wheel_positions.dart`, `feature_wheel.dart`; test `test/time/wheel_positions_test.dart`, `test/canvas/aspect_chord_test.dart`.

**Interfaces:**
- Produces: `final class AspectChord { const AspectChord({required Aspect aspect, required double firstLongitude, required double secondLongitude}) }` with `==`/`hashCode`/`toString`; `List<AspectChord> wheelAspectChords(Map<Body, EphemerisResult> results)`, unmodifiable, in `findAspects` order.
- Consumes: `findAspects(Map<Body, EclipticPosition>)` from `astro_core`.

- [ ] **Step 1: Write the failing tests.**
  - **Setup:** every `wheelAspectChords` test hand-builds its `Map<Body, EphemerisResult>`, e.g. `{Body.sun: EphemerisSuccess(EclipticPosition(longitude: 0, speed: 1)), Body.mars: ...}`, holding only the bodies under test (plus an `OutsideSupportedRange` for a failing one). `FakePort` is not used here: it fills every body it is not given, which would add chords. `FakePort` is for the screen and fidelity tests only (see Task 4 for the pair filter).
  - Sun 0, Mars 8.0 gives one chord, kind `conjunction`, `firstLongitude 0`, `secondLongitude 8`, first and second in `Body` order; Mars 8.5 gives none.
  - Edges, one chord each at the edge and none 0.5 beyond: Sun 0 / Venus 64 (sextile) and 64.5; Sun 0 / Jupiter 188 (opposition) and 188.5; Sun 0 / Saturn 96 (square, 90 + 6) and 96.5; Sun 0 / Uranus 126 (trine) and 126.5. Each case is built from the two bodies only, and asserts the full chord list.
  - Node: the node at 0 with the Sun at 0 gives no chord; the node at 180 with the Sun at 0 gives none.
  - Failure: a result map where Mars is `OutsideSupportedRange` and Sun/Moon are at an exact trine gives the Sun-Moon chord only.
  - Empty map and a one-body map give an empty list; the list is unmodifiable.
  - `AspectChord` equality over all three fields.
  - The chord carries the true longitude: the result's longitude, bit for bit (use 227.05 and 228.69, the kit's Sun and Moon; they are a conjunction).
- [ ] **Step 2: Run** the two test files. Expected: FAIL (undefined symbols).
- [ ] **Step 3: Implement** the type and the function (successes only, one `findAspects` call, map each `Aspect` to a chord by reading the two longitudes from the same map). Export `aspect_chord.dart`.
- [ ] **Step 4: Run** the same files. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-007): turn the wheel's positions into aspect chords`.

### Task 3: The chords layer

**Files:** create `canvas/aspect_chords_layer.dart`; modify `feature_wheel.dart`; test `test/canvas/aspect_chords_layer_test.dart` (recording canvas, as `body_markers_layer_test.dart`).

**Interfaces:**
- Produces: `final class AspectChordsLayer implements WheelLayer { AspectChordsLayer(Iterable<AspectChord> chords); final List<AspectChord> chords; }` (unmodifiable list, `==` by the chord list, `hashCode`).
- Consumes: `WheelPaintContext.aspectColors` (Task 1), `AspectChord` (Task 2).

- [ ] **Step 1: Write the failing tests.**
  - One `drawLine` per chord, nothing else drawn, in the chord order.
  - Endpoints: for chords at pointer 0 and at pointer 123.4, desktop and compact proportions, both ends equal `g.offsetOf(longitude, p.innerDiscRadius, pointerLongitude: pointer)` within 1e-6, so each end is on the disc rim at the **true** longitude.
  - Stroke width equals `g.radius / 300 * 1.3`; `strokeCap` is butt; style stroke.
  - Colour: conjunction uses `conj` (amber), sextile and trine `soft`, square and opposition `hard`, each with alpha `closeTo(token.a * 0.9, 1e-6)` (`withValues` stores a float), in both themes (graphite and porcelain), compared to the token values, not to literals in the layer.
  - A chord list built from a spread pair (a hand-built two-body result map, Sun 227.05 and Moon 228.69, through `wheelMarkers(wheelLongitudes(results), separation: 11)` and `wheelAspectChords(results)`): the line ends equal the true-longitude offsets and differ from the displayed-longitude offsets.
  - Empty list paints nothing and does not throw.
  - `BodyMarker` and chord layers together: with the layer order `InnerDiscLayer`, chords, markers, the recorded draw order puts every chord line before the first marker connector.
  - Layer equality (same chords equal, different chord not) and that two `AspectChordsLayer` over equal lists are `==` (so the painter does not repaint on rebuild).
- [ ] **Step 2: Run** `cd packages/feature_wheel && $FLUTTER test test/canvas/aspect_chords_layer_test.dart`. Expected: FAIL (undefined `AspectChordsLayer`).
- [ ] **Step 3: Implement** the layer as D3, one `Paint` per draw (a recording canvas keeps the object it was given). Doc comment names the kit origin, true positions only, and the node rule.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-007): draw the aspect chords on the inner disc`.

### Task 4: Wire the screen and prove the boundary cases

**Files:** modify `wheel_screen.dart`; test `test/wheel_screen_test.dart`.

**Interfaces:**
- Consumes: `wheelAspectChords`, `AspectChordsLayer`.
- Produces: the screen's layer order: sign ring, degree scale, inner disc, **chords**, body markers, pointer.

- [ ] **Step 1: Write the failing tests** (the screen's existing harness with `FakePort(longitudes: ...)`):
  - The painter's layer list has `AspectChordsLayer` between `InnerDiscLayer` and `BodyMarkersLayer`.
  - T-ASP-1 edges visible on the screen (criterion 3): the screen computes all eleven bodies, and `FakePort` gives any body it is not told the default longitude, so the chord list holds other chords too. For each pair in Task 2's edge table the test therefore filters the screen's chords layer by `aspect.first` and `aspect.second` (the other nine bodies stay at their defaults and are ignored): at the edge one chord of the right kind, 0.5 beyond it none. Two ports (edge and beyond) are built, no moment change is needed.
  - Node: the node at the Sun's longitude gives no chord naming the node, and over the fully populated chart no chord's `aspect.first` or `aspect.second` is `Body.node` (assert over every chord).
  - Failure: with Mars failing, the "positions unavailable" notice names Mars, the chords layer holds only chords among the other bodies, and a chart with no failures shows no notice.
  - Identity: rebuilding the screen with the same results (a drag) does not rebuild the chords layer (the layer instance in the painter is the same), so a drag repaints no more than before.
- [ ] **Step 2: Run** `$FLUTTER test test/wheel_screen_test.dart`. Expected: FAIL (no chords layer).
- [ ] **Step 3: Implement** in `_refresh`: `AspectChordsLayer(wheelAspectChords(results))` between `_fixed` and the markers.
- [ ] **Step 4: Run** the file, then the whole `feature_wheel` suite. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-007): show the aspect chords on the wheel screen`.

### Task 5: Fidelity to the kit's render

**Files:** create `tool/wheel/render_aspect_chord_references.dart` (from `render_body_marker_references.dart`, same `kit_reference.dart` helpers: Chrome renders of `wheelSVG` with everything but the inner disc and the chords hidden, at 644 x 656, R = 300, `pointerLon` 227.05, desktop and compact, dark and light); `test/fixtures/aspect_chords/` (four PNGs, `manifest.json` with the kit files' SHA-256, `README.md` with the measurement); `test/canvas/aspect_chords_fidelity_test.dart`.

- [ ] **Step 1: Write the failing test.** It renders `InnerDiscLayer` and `AspectChordsLayer` for the kit's sample positions (the chords from `wheelAspectChords` over a `FakePort` carrying the kit's 11 `BODIES` longitudes: Sun 227.05, Moon 228.69, Mercury 216.20, Venus 202.80, Mars 138.45, Jupiter 143.60, Saturn 3.74, Uranus 61.97, Neptune 359.69, Pluto 302.87, Node 326.32) and compares with the Chrome reference: the mean absolute difference over the inner disc, and for each chord the ink at the midpoint is in the chord's colour (within a tolerance set from the measured values). It also asserts the sample yields the same chord count the kit's `aspectsOf` draws (counted from the reference tool's output stored in the manifest).
- [ ] **Step 2: Run** the test. Expected: FAIL (missing fixtures).
- [ ] **Step 3: Generate the references** with `$DART run tool/wheel/render_aspect_chord_references.dart` (needs local Chrome; the way the body-marker tool runs), record the measured values in the README, set ceilings as the worst value x 1.5 rounded up to 0.05 (the body-marker rule).
- [ ] **Step 4: Run** the test. Expected: PASS.
- [ ] **Step 5: Commit** `test(ZOD-WHL-007): check the chords against the kit's render`.

### Task 6: Verify and record

- [ ] Run, one package at a time: `cd packages/feature_wheel && $FLUTTER test`; `$FLUTTER analyze`; `$DART format --set-exit-if-changed .` in the package and for `tool/wheel`. Also the root architecture guards (`cd <repo root> && $FLUTTER test test/architecture`; the relevant ones are the no-colour-literal and no-magic-dimension guards, which the layer's 1.3 and 0.9 constants must satisfy; the exact guard file names are read from `test/architecture` and `docs/ci.md` section 9 when running). Record actual commands, counts and the head commit.
- [ ] Independent whole-branch review by a fresh reviewer (Section 5 step 5); fix important findings test-first.
- [ ] Update the task file (tick criteria 1 and 2 and 3 with the evidence; criterion 3 is "visually verifiable": ticked from the screen's layer test and the fidelity render, with a scope note that the app has no route to the wheel until ZOD-WHL-025, so there is no device check), `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, verification, git state).
- [ ] Commit, push, open the PR into `main`, record the PR link.

## Execution method

Sequential in this session (`executing-plans`). The tasks share `WheelPaintContext` and the screen's layer list in order, so none is independent; no subagent use except the plan review and the final branch review.

## Plan review

**Round 1 (2026-12-06): approve after corrections.** No Critical finding.
- **I1 Important, D4 garbled with a dead layer check:** applied. D4 now states the node is excluded by construction (`findAspects`, the `Aspect` constructor), the layer adds no check, and the evidence is the adapter tests and a screen test over a full chart.
- **I2 Important, Task 2 test setup ambiguous (`FakePort` fills missing bodies):** applied. Adapter tests hand-build their result maps; `FakePort` is for the screen and fidelity tests only; the spread-pair test is built by hand.
- **I3 Important, Task 4 edge tests could not hold "one chord / none" with eleven bodies:** applied, option (a): filter the chords by the pair under test.
- **I4 Important, Task 1 file list incomplete:** applied. `wheel_canvas_test.dart` and `test/support/wheel_harness.dart` added to Task 1 and the file structure.
- **M1 (guard command), M2 (ASP-002 hand-off, note written in its task file), M3 (Body order verified against `kit.js` 169-181), M4 (alpha tolerance):** applied.
- **M5 (Task 2 cross-reference to Task 4's pair filter):** applied.

**Round 2 (focused): approve.** All round 1 findings resolved; no new Critical or Important finding. Open item: criterion 3 ("visually verifiable") is evidenced by the screen's layer tests and the Chrome-render fidelity check, with the on-device look left to ZOD-WHL-025 (no route to `WheelScreen` exists yet).
