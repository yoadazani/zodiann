# ZOD-WHL-006 Retrograde Indicator Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, in order, in one session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mark each backward-moving body with ℞ beside its degree label on the wheel; never mark the mean node (WH-5).

**Architecture:** `BodyMarker` carries the `BodyMotion` that `motionOf` (astro_core, ZOD-EPH-005) returns. `wheelMarkers` reads it from the ephemeris results, and `BodyMarkersLayer` appends ℞ to the label's paragraph. No new layer, widget, token, string or dependency.

**Tech Stack:** Flutter, `feature_wheel`, `astro_core`, `shared_ui` (`ZodiannGlyphs`, `AspectColors`).

**Spec:** [`ZOD-WHL-006`](../development/zodiac-wheel/ZOD-WHL-006-render-the-retrograde-indicator.md); `assets/zodiann-specification.md` WH-5; `design-reference/zodiann/MASTER.md` §2.3; `_source/kit.js` `wheelSVG` (line 339) and `_source/kit.css` `.wheel .body-deg` (lines 313-314).

## Decisions

- **D1. `BodyMarker.motion`** is a `BodyMotion`, default `BodyMotion.direct`, part of `==`, `hashCode` and `toString`. The factory throws `ArgumentError` for `BodyMotion.retrograde` on a body with `Body.hasConstantMeanRetrograde`, so no caller can put ℞ beside the node.
- **D2. `wheelMarkers` takes the ephemeris results** (`Map<Body, EphemerisResult>`, as `wheelAspectChords` does) instead of longitudes, so a marker's longitude and motion cannot come from different sources and no caller can omit the motion.
- **D3. Placement is the kit's:** ℞ is part of the label's own paragraph, directly after `°` with no space, the same size and weight (600), and the whole `6°℞` is centred on the label point. Its colour is `AspectColors.hard` (`asp-hard`).
- **D4. The glyph is `ZodiannGlyphs.retrograde`** (U+211E U+FE0E), drawn from Noto Sans through the label style's existing fallback chain (ZOD-FND-007). Only Noto Sans Regular is bundled, so weight 600 is synthesized, as in the positions table.
- **D5. Chrome references draw ℞ with the bundled Noto Sans.** The kit ships no font with ℞, so Chrome would take one from the operating system. The render tool declares the bundled file for `.body-deg .rx`. The designer's screenshot therefore shows a serifed ℞ where the app draws a sans one.
- **D6. The task file's sample list is wrong:** it names Jupiter. The kit data and the screenshot mark Mercury, Venus, Saturn, Uranus and Neptune. Follow the kit; record the correction as a task note without rewriting the task's text.

## Global Constraints

- ℞ only when `motionOf` gives `BodyMotion.retrograde` (negative speed); zero speed is direct; never for `meanRetrograde` (the node).
- `asp-hard`: `#F2555A` dark, `#DC3545` light. Layers hold no colour literals (ARCH-7); tests type the literals.
- Text on the wheel is always LTR (L-6). No widget per body (ARCH-5).
- Run Flutter as `"$HOME/fvm/versions/3.50.0/bin/flutter"` (Dart likewise), not through `fvm.bat`. Run one package at a time.

## Review Focus

1. A station: a body's motion flips while its longitude is unchanged. The wheel must repaint (Task 1, layer equality).
2. The mean node with its real, always negative speed gets no ℞ (Task 1).
3. A speed of exactly zero shows no ℞ (Task 1).
4. ℞ comes from a fallback font and must not move the degree digits up or down (Task 2).
5. Retrograde bodies packed at the 11° spread: the wider labels must still not collide on the desktop wheel (Task 2).

## Known limit (not fixed here)

`6°℞` is about 1.5 times as wide as `6°`. In the compact wheel (labels 19 units) neighbouring labels can overlap, at the current 11° spread and probably at the kit's 16° too. ZOD-WHL-024 owns the compact drawing; Task 3 writes it a note.

## Files

| File | Change |
|---|---|
| `packages/feature_wheel/lib/src/canvas/body_marker.dart` | `motion` |
| `packages/feature_wheel/lib/src/time/wheel_positions.dart` | `wheelMarkers(results, …)` |
| `packages/feature_wheel/lib/src/wheel_screen.dart` | pass `results` |
| `packages/feature_wheel/lib/src/canvas/body_markers_layer.dart` | draw ℞ |
| `packages/feature_wheel/test/support/fake_port.dart` | `speeds` |
| `packages/feature_wheel/test/time/wheel_positions_test.dart`, `test/canvas/body_spread_legibility_test.dart`, `test/canvas/aspect_chords_layer_test.dart` | new `wheelMarkers` input; new tests |
| `packages/feature_wheel/test/canvas/body_markers_layer_test.dart`, `test/wheel_screen_test.dart` | new tests |
| `tool/wheel/render_body_marker_references.dart`, `test/fixtures/body_markers/*`, `test/canvas/body_markers_fidelity_test.dart` | references with ℞ |

---

### Task 1: The marker carries the motion

**Files:** `body_marker.dart`, `wheel_positions.dart`, `wheel_screen.dart`, `fake_port.dart` and the tests of `wheelMarkers`, `BodyMarker` and `WheelScreen` listed above.

**Interfaces:**
- Consumes: `BodyMotion`, `motionOf(Body, EclipticPosition)` from `astro_core`.
- Produces:
  - `factory BodyMarker(Body body, double longitude, {double? displayLongitude, BodyMotion motion = BodyMotion.direct})`, field `final BodyMotion motion`.
  - `List<BodyMarker> wheelMarkers(Map<Body, EphemerisResult> results, {required double separation})`: one marker per successful result, in `Body` order, spread as before over `wheelLongitudes(results)`.
  - `FakePort({…, Map<Body, double>? speeds})`: a body missing from it keeps speed 1.

- [ ] **Step 1: Write the failing tests.**
  - `body_markers_layer_test.dart`, group `the markers value`:
    - `BodyMarker(Body.sun, 1).motion` is `BodyMotion.direct`.
    - `BodyMarkersLayer([BodyMarker(Body.mars, 10, motion: BodyMotion.retrograde)])` is unequal to `BodyMarkersLayer([BodyMarker(Body.mars, 10)])`.
    - `() => BodyMarker(Body.node, 1, motion: BodyMotion.retrograde)` `throwsArgumentError`; `motion: BodyMotion.meanRetrograde` on the node does not throw.
  - `wheel_positions_test.dart`: with `FakePort(speeds: {Body.mercury: -0.5, Body.venus: 0, Body.node: -0.05})`, the markers' motions are `retrograde` for Mercury, `direct` for Venus and the Sun, `meanRetrograde` for the node. A failed body still has no marker.
  - `wheel_screen_test.dart`: pump the screen with `FakePort(speeds: {Body.saturn: -0.1})`; the screen's `BodyMarkersLayer` has `retrograde` for Saturn only (besides the node's `meanRetrograde`).
  - Update the existing `wheelMarkers` calls to pass results. In `wheel_positions_test.dart` and `body_spread_legibility_test.dart` build them with `computeWheelPositions(FakePort(longitudes: …), moment)`; where a test used only some bodies, pass `results` filtered to those keys. Keep every existing assertion.
- [ ] **Step 2: Run, expect compile failures** (`motion`, `speeds` undefined): `flutter test test/time/wheel_positions_test.dart test/canvas/body_markers_layer_test.dart test/wheel_screen_test.dart` in `packages/feature_wheel`.
- [ ] **Step 3: Implement** the three signatures above, and in `wheel_screen.dart` call `wheelMarkers(results, separation: BodySpread.desktopSeparation)`.
- [ ] **Step 4: Run `flutter test` in `feature_wheel`:** all pass.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-006): carry each body's motion on its wheel marker`.

### Task 2: Draw ℞ beside the label

**Files:** `body_markers_layer.dart`, `body_markers_layer_test.dart`.

**Interfaces:**
- Consumes: `BodyMarker.motion`, `ZodiannGlyphs.retrograde`, `context.aspectColors.hard`.
- Produces: no API change. One paragraph per label, as before (six draws per marker).

- [ ] **Step 1: Write the failing tests** (group `glyphs and labels in the bundled fonts`, which already loads the fonts).
  - `a retrograde label is the degree followed by ℞ in asp-hard`: for dark (`0xFFF2555A`) and light (`0xFFDC3545`), the pixels around the label of `BodyMarker(Body.mercury, 216.20, motion: BodyMotion.retrograde)` equal those of an expected painter drawing `TextSpan(text: '6°', style: <label style>, children: [TextSpan(text: '\u{211E}\u{FE0E}', style: TextStyle(color: <literal>))])` centred on the label point. They differ from the same drawing without the child, and from one with the child in the text colour. Crop 20 x 9 px each side, so the whole `6°℞` is inside. In this test and the next, paint the layer with `pointerLongitude` equal to the marker's longitude and centre the expected painter and crop on `_at(lon, 164, lon)`: the disc is then straight above the label and outside the crop (at pointer 0 it enters it). Give `layerRender` pointer and theme parameters, so the light case paints the layer with `ZodiannTheme.porcelain` and the expected painter with porcelain's `text` colour.
  - `no ℞ for direct motion or the node`: the label pixels of a direct Mercury equal plain `6°`; those of `BodyMarker(Body.node, 326.32, motion: BodyMotion.meanRetrograde)` equal plain `26°`.
  - `℞ does not move the digits`: record `alphabeticBaseline` as well as height in `_Recording`; a retrograde and a direct marker at the same longitude give equal label height, baseline and vertical centre.
  - The expected painters of all label tests, including the existing `each label is the whole degree within the sign`, lay out with the forced strut of Step 3.
  - In the existing `Hebrew and text scale 2.0 draw the same pixels as English` test, mark Mercury, Venus, Saturn, Uranus and Neptune `retrograde`, so ℞ is covered.
  - `retrograde labels fit the desktop spread`: the laid-out width of `29°℞` at 11.5 / w600 is below `2 * 164 * sin(5.5°)` (31.4 px), the distance between two label points at the 11° spread.
- [ ] **Step 2: Run** `flutter test test/canvas/body_markers_layer_test.dart`: the first test fails (no ℞ drawn).
- [ ] **Step 3: Implement:** let the local `text` helper take an `InlineSpan`, and give the label a child `TextSpan` for ℞ when `marker.motion == BodyMotion.retrograde`. Give every label a forced `StrutStyle` built from the label style (the glyph's `strutOf` pattern): without it ℞'s fallback font moves the baseline by 0.15 px. Update the class doc comment.
- [ ] **Step 4: Run again:** all pass. If the width test fails, stop and ask: the kit's placement would then collide on desktop. Then temporarily remove the label strut: `℞ does not move the digits` must fail on the baseline; restore.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-006): draw ℞ beside a retrograde body's degree`.

### Task 3: Fidelity against the kit, verification and records

**Files:** the render tool, `test/fixtures/body_markers/` (four PNGs, `manifest.json`, `README.md`), `body_markers_fidelity_test.dart`, task files, `TASKS.md`, `PROGRESS.md`.

**Interfaces:**
- Consumes: `renderReference(hideCss: …)` from `tool/wheel/kit_reference.dart` (unchanged).

- [ ] **Step 1: Change the render tool.** Remove `.body-deg .rx { display: none; }`; add to the CSS an `@font-face` named `ZodRetrograde` whose `src` is the file URL of `packages/shared_ui/assets/fonts/noto-sans/NotoSans-Regular.ttf` (built at run time with `Uri.file`; no absolute path in the source), and `.body-deg .rx { font-family: 'ZodRetrograde'; }`. Update the header comment. Run `dart run tool/wheel/render_body_marker_references.dart` from the root: four PNGs of 644 x 656. Look at them: five ℞ marks, none beside the node. The ℞ must be sans-serif; a serifed one, as in the designer's screenshot, means the bundled font did not load. To confirm, render once into a temporary folder with a `src` that names no file: those PNGs must differ from the real ones (identical pixels mean the bundled font never loaded). Undo that temporary change to the tool.
- [ ] **Step 2: Update the fidelity test.** Give the markers `retrograde` for Mercury, Venus, Saturn, Uranus and Neptune and `meanRetrograde` for the node (typed from `kit.js` `BODIES`), and call `loadWheelBodyFonts` and `loadWheelGlyphFonts` as now. Add per retrograde body a `℞ centroid` check: pixels within 60 per channel of the theme's `asp-hard` literal, in a box from the label point to `1.5 x labelSize` to its right (℞ is the right-hand end of the centred label) and `0.75 x labelSize` above and below, skipping pixels within `discR + 1` of any disc centre and within `dotR + 1` of any true-position dot (Mars's body colour equals `asp-hard`; light Venus is within 60 of it); present in both images and within 2 px. Keep every existing bound.
- [ ] **Step 3: Run** `flutter test test/canvas/body_markers_fidelity_test.dart`. Recalibrate only the four mean ceilings by the recorded rule (worst x 1.5, rounded up to 0.05) from the printed values, and update the README (what is shown, the font rule of D5, the SHA-256 of `NotoSans-Regular.ttf`, which the manifest does not hash, and the new measurements). A glyph, label, ℞ or dot bound that fails is a defect to fix, not a bound to raise.
- [ ] **Step 4: Prove the check can fail:** temporarily remove the ℞ child in the layer, run the fidelity test, expect a failure on `℞ centroid`; restore it. Then drop `retrograde` for Venus only in the test's markers and expect desktop dark, desktop light and compact light to fail on Venus's `℞ centroid`; compact dark fails earlier, on Mercury's label centroid (Venus's label sits inside Mercury's box), which is also expected; restore.
- [ ] **Step 5: Commit** `test(ZOD-WHL-006): check ℞ against the kit's rendering`.
- [ ] **Step 6: Independent whole-branch review** (superpowers:requesting-code-review); fix important findings test-first.
- [ ] **Step 7: Verify,** one package at a time: `flutter test`, `flutter analyze` and `dart format --set-exit-if-changed .` in `packages/feature_wheel`; `dart format --set-exit-if-changed tool/wheel`, `dart analyze --fatal-infos tool/wheel` and `dart test test/architecture` at the root. Record counts and the commit they cover.
- [ ] **Step 8: Records.**
  - Task file: tick the criteria the tests prove, set the status, add notes for D5 and D6.
  - Task notes: ZOD-WHL-024 (the compact label width, see Known limit), ZOD-WHL-025 (check ℞ on a device when the wheel is mounted), ZOD-WHL-013 (the canvas ℞ is not spoken; retrograde needs wording in the wheel's semantics).
  - `TASKS.md`, `PROGRESS.md`; commit, push, open the PR.

## Plan review

### Round 1: approve after corrections

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The label crop took in the body's own disc at pointer 0 | Applied: pointer at the marker's longitude; `layerRender` takes pointer and theme |
| I1 | Important | The ℞ centroid box could be satisfied by Venus's dot or Mercury's ℞ | Applied: right-hand box, dots skipped, Venus-only mutant added |
| M1 | Minor | The strut is certainly needed (baseline moves 0.15 px) | Applied: unconditional |
| M2 | Minor | No Hebrew or text-scale test painted ℞ | Applied |
| M3 | Minor | The render tool was not analyzed | Applied |
| M4 | Minor | Nothing showed that Chrome loaded the declared font | Applied: sans-serif check |

### Round 2: approve

All round 1 findings resolved. No Critical or Important finding; nothing open.

| ID | Severity | Finding | Done |
|---|---|---|---|
| M1 | Minor | The Venus-only mutant's expected result was inaccurate | Applied |
| M2 | Minor | The digits test was never seen to fail | Applied: strut mutant |
| M3 | Minor | The font-load check rested on eyesight | Applied: missing-file comparison render |
| M4 | Minor | The font input was not recorded | Applied: its hash goes in the README |
