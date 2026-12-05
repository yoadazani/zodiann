# ZOD-WHL-004 Render body markers: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. No subagents for implementation: every task touches the same canvas files.

**Goal:** Draw each of the 11 bodies on the wheel: glyph disc, whole-degree label, connector line and true-position dot, over the inner disc.

**Architecture:** Two new `WheelLayer`s (ARCH-5: no widget per body). `InnerDiscLayer` is pure geometry and joins `WheelCanvas`'s default layers. `BodyMarkersLayer` receives an immutable list of `BodyMarker` values (body, true longitude, displayed longitude) and is a pure function of that list and its paint context. `ProportionGridLayer` is deleted.

**Tech Stack:** Flutter 3.50 / Dart 3.14, `feature_wheel`, `astro_core` (`Body`, `ZodiacPosition`, `normalizeDegrees`), `shared_ui` (`BodyColors`, `ZodiannSurfaces`, `ZodiannGlyphs`, `ZodiannTextStyles`), headless Chrome for references.

**Spec:** `assets/zodiann-specification.md` WH-3, WH-4, L-6; `design-reference/zodiann/MASTER.md` §2.3, §7.2; `design-reference/zodiann/_source/kit.js` `wheelSVG` and `kit.css` lines 309-314; task file `docs/development/zodiac-wheel/ZOD-WHL-004-render-body-markers-glyph-degree-label-connector-true-position-dot.md`.

**Gate 1 basis:** ZOD-TST-001…013 and ZOD-TST-017 are Done.

## Decisions

- **P1: the inner disc is its own layer, not part of the body layer.** The task file's note says to move the fill "into the body layer". The kit draws disc, then aspect chords, then bodies (`kit.js` `wheelSVG`), so ZOD-WHL-007 must paint between the disc and the dots. One body layer would put the chords either under the disc (hidden) or over the dots.
- **P2: marker data enters through the layer's constructor, not `WheelState`.** Positions are derived from the screen's time (ARCH-3), which does not exist yet. `WheelState` is unchanged.
- **P3: `displayLongitude` is the seam for ZOD-WHL-005.** It defaults to the true longitude. No spreading here; the layer draws a displaced marker correctly when given one, so criterion 2 is testable now.
- **P4: the kit decides what MASTER leaves open** (the ZOD-WHL-003 precedent): connector from `tickInnerEdge − 1` unit to `bodyDiscRadiusAt + bodyDiscRadius + 1` unit; disc filled `surface` with a 1.2-unit outline in the body colour; glyph raised 0.5 unit; label in `text`, weight 600; per body the order is connector, disc, glyph, label, dot, bodies in `Body.values` order.
- **P5: no ℞** (ZOD-WHL-006).
- **P6: `BodyMarkersLayer` is not a default layer.** There is no source of positions in the app yet, so the app does not show bodies after this task. ZOD-WHL-014 supplies the positions and adds the layer to the screen.

## Global Constraints

- **ARCH-5:** one `CustomPainter`, one `RepaintBoundary`; no widget per body.
- **ARCH-7:** no colour literal in `lib/`; colours from `BodyColors` and `ZodiannSurfaces`.
- **L-6:** the drawing never mirrors; text is laid out with the context's `TextDirection.ltr`; no branch on direction.
- **ARCH-8 and the dimension guard** (`test/architecture/no_magic_dimensions_test.dart`): lengths and stroke widths come from `WheelProportions` fractions (kit units / 300).
- **Typography:** glyphs from `ZodiannGlyphs.body`, styles from the context's `glyphStyle` / `labelStyle` via `copyWith`; sizes from the table, never scaled by `MediaQuery.textScaler`.
- **Degree label:** `ZodiacPosition.fromLongitude(longitude).degree` followed by `°`; never `% 30`.
- **Imports:** `material_ui`, never `material.dart`.
- **Commands:** call the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, `.fvm/flutter_sdk/bin/dart`) so a failure exits non-zero. After a `flutter test` from the root, check `git status`; if tracked files under `packages/shared_ui/lib/l10n` were deleted, restore them.
- **Before every commit:** `.fvm/flutter_sdk/bin/dart run melos run lint`, expect exit 0.
- **Scope:** no spreading, ℞, aspects, pointer, interaction, router or position wiring.

## Review Focus

- **The 0° wrap:** true 359.69, displayed 1.2: the label reads `29°`, the connector runs the short way, the dot stays at 359.69. (Task 2)
- **Sign boundaries:** 29.99999 reads `29°`, 30.0 reads `0°`, −0.5 reads `29°`; `30°` never appears. (Task 2)
- **Bad input:** a NaN or infinite true or displayed longitude, or the same body twice, throws `ArgumentError` at construction, not during paint. (Task 2)
- **Stale paint:** a changed longitude or theme repaints; an equal list does not. (Task 2)
- **Empty list and tiny radius** (R = 1): paints without exception or NaN offset. (Task 2)

Close bodies given no `displayLongitude` overlap. Keeping a cluster legible is ZOD-WHL-005's work, not this task's.

## File Structure

All paths under `packages/feature_wheel/` unless they start with `tool/` or `docs/`.

| File | Responsibility |
|---|---|
| `lib/src/canvas/inner_disc_layer.dart` (create) | `InnerDiscLayer` |
| `lib/src/canvas/body_marker.dart` (create) | `BodyMarker` value |
| `lib/src/canvas/body_markers_layer.dart` (create) | `BodyMarkersLayer` |
| `lib/src/canvas/wheel_layer.dart`, `wheel_painter.dart`, `wheel_canvas.dart` (modify) | `bodyColors` in the context; new default layer list |
| `lib/src/geometry/wheel_proportions.dart` (modify) | four new fields |
| `lib/src/canvas/proportion_grid_layer.dart`, `test/canvas/proportion_grid_test.dart` (delete) | scaffolding retired |
| `lib/feature_wheel.dart` (modify) | exports |
| `test/canvas/inner_disc_layer_test.dart`, `body_markers_layer_test.dart`, `body_markers_fidelity_test.dart` (create) | tests |
| `test/fixtures/body_markers/` (create), `tool/wheel/render_body_marker_references.dart` (create) | Chrome references |

---

### Task 1: Inner disc layer, grid retired

**Files:** create `inner_disc_layer.dart`, `inner_disc_layer_test.dart`; modify `wheel_canvas.dart`, `feature_wheel.dart`, `test/canvas/wheel_canvas_test.dart`, `test/canvas/degree_scale_layer_test.dart`, `test/support/wheel_harness.dart`; delete the grid layer and its test.

**Interfaces:**
- Produces: `final class InnerDiscLayer implements WheelLayer { const InnerDiscLayer(); }`; default layers `[SignRingLayer(), DegreeScaleLayer(), InnerDiscLayer()]`.

- [ ] **Step 1: Write the failing tests.**
  - `inner_disc_layer_test.dart`, for both tables at 644×656 and 322×328: exactly two `drawCircle` calls at the centre, a fill in `surfaces.bgRaised` then a stroke in `surfaces.line` of width `R/300`; radius = printed fraction (desktop 0.453, compact 0.373) × R, tolerance 0.0005 R. Both themes.
  - `wheel_canvas_test.dart`: rename the default-layers test to `the default layers are the sign ring, the degree scale, then the inner disc` and assert length 3 and `layers[2]` is `InnerDiscLayer`; replace each `ProportionGridLayer()` with `InnerDiscLayer()`.
  - `wheel_harness.dart`: `pumpWheelCanvas` passes its own default list; set it to `[SignRingLayer(), DegreeScaleLayer(), InnerDiscLayer()]`.
  - `degree_scale_layer_test.dart`: rename its default-canvas test to include the inner disc and assert the two disc circles after the lines.
- [ ] **Step 2: Run** `.fvm/flutter_sdk/bin/flutter test packages/feature_wheel/test/canvas`; expect FAIL (`InnerDiscLayer` undefined).
- [ ] **Step 3: Implement** `InnerDiscLayer` (one `Paint` per circle, as the other layers do), add it to the defaults and exports, delete the grid files. Update doc comments that name the grid.
- [ ] **Step 4: Run** `.fvm/flutter_sdk/bin/flutter test packages/feature_wheel`; expect PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-004): draw the inner disc and retire the proportion grid`

### Task 2: Body markers

**Files:** create `body_marker.dart`, `body_markers_layer.dart`, `body_markers_layer_test.dart`; modify `wheel_layer.dart`, `wheel_painter.dart`, `wheel_canvas.dart`, `wheel_proportions.dart`, `feature_wheel.dart`, and the existing tests that build a `WheelPaintContext`, a `WheelPainter` or a `WheelProportions`; `test/support/load_wheel_fonts.dart`, `test/support/wheel_harness.dart`.

**Interfaces:**
- Consumes: the Task 1 default list.
- Produces:
  - `final class BodyMarker` (immutable, `==`/`hashCode`): `factory BodyMarker(Body body, double longitude, {double? displayLongitude})`; fields `Body body`, `double longitude`, `double displayLongitude`, both normalized with `normalizeDegrees`.
  - `final class BodyMarkersLayer implements WheelLayer`: `BodyMarkersLayer(Iterable<BodyMarker> markers)`; `List<BodyMarker> get markers` (unmodifiable, sorted by `body.index`); `==`/`hashCode` over the list. Throws `ArgumentError` for a repeated body.
  - `BodyMarkersLayer.glyphCentringFactor` and `labelCentringFactor`: static const, a fraction of the font size, initially 0 (the `SignRingLayer` / `DegreeScaleLayer` pattern).
  - `WheelPaintContext` and `WheelPainter`: required `BodyColors bodyColors`, compared in `shouldRepaint`; `WheelCanvas` reads it from the theme.
  - `WheelProportions` fields, same in both tables, in `==`/`hashCode`: `bodyConnectorStroke` = 1/300, `bodyDiscStroke` = 1.2/300, `bodyConnectorClearance` = 1/300, `bodyGlyphRise` = 0.5/300.

- [ ] **Step 1: Write the failing tests.** Use a recording canvas as `degree_scale_layer_test.dart` does. Expected geometry is computed by a test-local `angle = 90 + lon − pointer` helper and literal kit units, not by `WheelGeometry` or the table. Fixture: the 11 kit `BODIES` longitudes (`kit.js:169-181`).
  - `draws connector, disc, glyph, label and dot for all 11 bodies, in Body order`: per body, with units desktop / compact:
    - line from true longitude at 249 / 239 to displayed longitude at 207 / 202, width 1, body colour at alpha × 0.75;
    - circle at displayed, 192 / 180, radius 14 / 21: fill `surface`, then stroke body colour, width 1.2;
    - text `ZodiannGlyphs.body(body)`, size 17 / 27, body colour, centred at that point + (0, −0.5 unit + `glyphCentringFactor` × size);
    - text `'<n>°'`, centred at displayed, 164 / 140, + (0, `labelCentringFactor` × size); size 11.5 / 19, `FontWeight.w600`, `surfaces.text`;
    - fill circle at **true** longitude, 136 / 112, radius 3.2 / 4.5, body colour.
  - The recording canvas checks positions, paint and paragraph metrics only; a recorded `Paragraph` exposes no text.
  - Text identity is checked by pixels, with `setUpAll` calling `loadWheelGlyphFonts()` and `loadWheelBodyFonts()`, one marker per render (Sun and Moon overlap). The glyph crop equals an independent `TextPainter` render of that body's glyph and differs from another body's. The label crop equals a render of the literal `'<n>°'` and differs from `'<n±1>°'`. Cover all 11 fixture labels, `17°, 18°, 6°, 22°, 18°, 23°, 3°, 1°, 29°, 2°, 26°`, the boundary cases and the 0° wrap. Each glyph also measures differently from the same string in a missing family, and ends in U+FE0E.
  - Pass the fixture reversed: draw order and `markers` are still in `Body` order, and both layers are equal with equal `hashCode`. Mutating the source list afterwards changes nothing; `markers` rejects `add`.
  - Layers differing only in one `longitude`, only in one `displayLongitude`, or only in the set of bodies are unequal.
  - A subset (Sun and node) draws exactly those two.
  - `shouldRepaint` is true when only `bodyColors` changes.
  - `a displaced marker moves disc, glyph, label and connector end, not the connector start or dot`.
  - The five Review Focus cases, by the names given there.
  - `rotates with the pointer and keeps text upright` at pointer 123.4 and 359.9.
  - Widget tests, with `layers: [BodyMarkersLayer(fixture)]` and the glyph and body fonts loaded: no new widgets under `WheelCanvas`; for both tables and both themes, pumping `SizedBox.shrink()` between renders, `he` and `he` at text scale 2.0 are byte-identical to `en` at 1.0. `OrientationProbeLayer` records `bodyColors`; each theme gives its own.
  - Table test: the four new fields have the values above, and each takes part in `==` and `hashCode` (extend the `variant` helper in `wheel_proportions_test.dart`).
- [ ] **Step 2: Run** `.fvm/flutter_sdk/bin/flutter test packages/feature_wheel`; expect FAIL (undefined names).
- [ ] **Step 3: Implement** the interfaces above. Dispose every `TextPainter`; one `Paint` per draw call. Add `loadWheelBodyFonts()` to the test support, loading IBM Plex Sans Regular and SemiBold (and the Hebrew pair) through one `FontLoader` per family.
- [ ] **Step 4: Run** the same command; expect PASS. If the `en` / `he` renders differ, stop and report it with both images; do not relax the test.
- [ ] **Step 5: Run** `.fvm/flutter_sdk/bin/dart test test/architecture`; expect PASS.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-004): draw the body markers`

### Task 3: Fidelity against the design

**Files:** create `tool/wheel/render_body_marker_references.dart`, `test/fixtures/body_markers/` (four PNGs, `manifest.json`, `README.md`), `test/canvas/body_markers_fidelity_test.dart`.

**Interfaces:**
- Consumes: `BodyMarkersLayer`, `InnerDiscLayer`, `tool/wheel/kit_reference.dart` (`renderReference`, `writeReferenceManifest`).

- [ ] **Step 1: Write the render tool**, following `render_degree_scale_references.dart`, prefix `markers`, with
  `svg.wheel > *:not(.inner):not(.connector):not(.body-bg):not(.body-glyph):not(.body-deg):not(circle:not([class])) { display: none; } .body-deg .rx { display: none; }`
- [ ] **Step 2: Run** `.fvm/flutter_sdk/bin/dart run tool/wheel/render_body_marker_references.dart`; expect four 644×656 PNGs. Open them: 11 markers and the disc, nothing else.
- [ ] **Step 3: Write the fidelity test**, following `degree_scale_fidelity_test.dart`; `setUpAll` calls `loadWheelGlyphFonts()` and `loadWheelBodyFonts()`. Layers `[InnerDiscLayer(), BodyMarkersLayer(…)]`, pointer 227.05. Displayed longitudes come from an exact test-local port of `kit.js` `spreadDisplay` (lines 282-294: the `+ .01` push, 400 iterations, re-sort per pass) with separation 11 desktop, 16 compact, so the render matches the kit's displaced markers. Assert the manifest's pointer, size and radius. Per body, compare ink centroids: dot (≤ 1 px), glyph (≤ 2 px), label (≤ 2 px); connector midpoint present in both. Every window must have ink in both images:
  - Glyph: only pixels within (disc radius − 2 units) of the expected disc centre; background is that disc's fill.
  - Label: a box of ±1.0 × font size by ±0.75 × font size; background is a clear pixel on the same side of the inner disc.
  - Dot: radius = dot radius + 1, weighting only pixels that match the body colour (each channel within 24 of the theme's value; a different tolerance is recorded in the README) (the inner-disc outline crosses every dot).
  - Overlapping dots (Sun/Moon; compact Neptune/Saturn): assert the later-drawn one only.

  The test writes its desktop dark capture to `$WHEEL_PNG_DIR` when set (the `wheel_screen_test.dart` pattern). Plus the mean absolute difference over the annulus from `innerDisc − 6` to `tickInnerEdge` units, with the ceiling calibrated as worst × 1.5 rounded up to 0.05.
- [ ] **Step 4: Run** it, record the measured values in the fixtures `README.md`, set the ceilings, rerun; expect PASS. A centroid beyond its bound is a drawing defect to fix, not a bound to raise. The one allowed adjustment is `glyphCentringFactor` or `labelCentringFactor`, one value for both tables, recorded in the README.
- [ ] **Step 5: Mutation proof:** temporarily (a) swap the dot to the displayed longitude, (b) drop the 0.75 connector opacity, (c) mirror the angle; confirm a test fails for each; revert.
- [ ] **Step 6: Compare by eye** a captured desktop render with `design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png`; note any difference in the README (℞ is expected to be absent). Also record there the overlapping dots, and that the compact kit swaps the Sun and Moon discs and crosses their connectors.
- [ ] **Step 7: Commit** `test(ZOD-WHL-004): compare the body markers with the design kit`

### Task 4: Review, verification, records

- [ ] **Step 1:** independent whole-branch review by a fresh reviewer (skill Section 5 step 5); fix Critical and Important findings test-first.
- [ ] **Step 2:** run `.fvm/flutter_sdk/bin/dart run melos run lint` then, one at a time and from inside each package directory, `../../.fvm/flutter_sdk/bin/dart test` for `packages/astro_core`, `packages/gann_core`, `packages/ephemeris_swiss` and `packages/ephemeris_astronomy`, and `../../.fvm/flutter_sdk/bin/flutter test` for `packages/feature_wheel`, `packages/shared_ui`, `packages/shared_storage` and `apps/astro_mobile` (`feature_square` and `shared_export_xlsx` have no `test/` folder); from the repository root, `.fvm/flutter_sdk/bin/dart test` (`test/architecture`, `test/design`). Each exits 0. Then, in `apps/astro_mobile`, `../../.fvm/flutter_sdk/bin/flutter build apk --debug` (build only, no install). Record commands, counts and the head commit.
- [ ] **Step 3:** tick the acceptance criteria that the results support, saying in the task file that criterion 3 is verified for separated markers and that unspread clusters are ZOD-WHL-005's. Update the task status, `TASKS.md`, `docs/PROGRESS.md` (plan path, P1, P2, verification, Git state). Record under PROGRESS Technical Decisions, and in `TASKS.md` §5.1: for wheel work, Gate 1 counts as passed on the basis of ZOD-TST-001…013 and ZOD-TST-017 being Done; the open computation-engine tasks do not block it.
- [ ] **Step 4:** add task-file notes:
  - ZOD-WHL-004: the disc fill is in `InnerDiscLayer`, not the body layer, so ZOD-WHL-007 can paint between them.
  - ZOD-WHL-005: set `BodyMarker.displayLongitude`; the layer needs no change; it owns the legibility of close clusters; the kit's compact spread swaps the Sun and Moon.
  - ZOD-WHL-006: add the motion to `BodyMarker`; ℞ goes beside the label.
  - ZOD-WHL-007: chords go between `InnerDiscLayer` and `BodyMarkersLayer`.
  - ZOD-WHL-014 (extend its existing note): also show a failed body, because the layer silently draws whatever subset it is given.
  - ZOD-WHL-024: the compact body sizes are already applied by this layer.
- [ ] **Step 5:** commit, push, open the PR, record its link (skill Section 8).

## Acceptance criteria mapping

| Criterion | Covered by |
|---|---|
| All 11 bodies render with glyph, colour, label, connector, dot | Task 2 layer test, Task 3 fidelity |
| Connector links true to displayed position | Task 2 displaced-marker test, Task 3 (kit spread) |
| No body relies on colour alone | Task 2: every marker draws its own glyph, checked per body by pixels; Task 3: legible with separated markers. Unspread close clusters are ZOD-WHL-005's |

## Risks

- Chrome and Flutter glyph centring may differ by more than 2 px for some body symbols; the fix is the single `glyphCentringFactor`; a per-table or per-body value would need a new decision.
- No phone run is planned: the app does not yet show bodies (P6). Glyph presentation on devices is covered by ZOD-UI-002's test.

## Plan review

**Round 1 (comprehensive): needs user decision.** No Critical findings.

| ID | Severity | Finding | Action |
|---|---|---|---|
| I1 | Important | Text identity not checkable on a recording canvas | Applied: pixel comparisons |
| I2 | Important | Centring factors absent from the interfaces | Applied |
| I3 | Important | Sort, copy, equality and repaint not caught by tests | Applied |
| I4 | Important | Widget renders could pass vacuously | Applied |
| I5 | Important | Test harness has its own default layers | Applied |
| I6 | Important | Centroid windows not specified | Applied |
| I7 | Important | Criterion 3 overstated for close clusters | Applied: limit stated |
| I8 | Important | Gate 1 basis not recorded | Applied (Task 4 Step 3) |
| I9 | Important | Lint and test commands missing | Applied |
| U1 | Decision | No task owns position wiring | Resolved: ZOD-WHL-014 |
| M1–M6 | Minor | Task note, label collision, hand-offs, capture method, table equality, spread port | Applied |
| M7 | Minor | Root `flutter test` may delete l10n files | Applied |


**Round 2 (focused): approve after corrections.** All round-1 findings resolved.

| ID | Severity | Finding | Action |
|---|---|---|---|
| C1 | Critical | Per-package test commands used a root-relative SDK path | Applied |
| M8–M12 | Minor | Label window, fidelity fonts, harness file, colour tolerance, line range | Applied |

No open items.
