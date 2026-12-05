# ZOD-WHL-009 Fixed pointer and "under the pointer" readout: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Draw the fixed pointer on the wheel and build the readout that shows the position under it, with a chip for each body within 3°.

**Architecture:** The pointer is a `const` `WheelLayer` painted last by the one wheel painter. The readout is a widget in `feature_wheel` that watches the screen's one provider for the pointer longitude and takes the body longitudes as an input. Which bodies are near is a pure function.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`ZodiacPosition`, `degreesApart`), `shared_ui` (tokens, text roles, `ZodiannLocalizations`).

**Spec:** `assets/zodiann-specification.md` WH-7, WH-15 (position format); `design-reference/zodiann/MASTER.md` §6, §7.2, §7.3; `_source/kit.js` `wheelSVG` and `T` strings; `_source/kit.css` `.wheel .pointer*`, `.num`; `_source/wheel.html` `.readout`, `.near`; task file `docs/development/zodiac-wheel/ZOD-WHL-009-implement-the-fixed-pointer-and-under-the-pointer-readout.md`.

## Decisions

- **D1. Positions are an input.** `UnderPointerReadout` takes `Map<Body, double> longitudes` (required, so a screen cannot forget it). ZOD-WHL-014 computes and passes them. No sample positions in shipped code.
- **D2. Task state after this plan: In Progress.** Criteria 1 and 3 are verified here. Criterion 2 ("drag or playback") stays open: ZOD-WHL-010 closes the drag half and ZOD-WHL-017 the playback half; whichever finishes second ticks it. ZOD-WHL-010, 014 and 018 may start once this task's implementation, host tests and independent code review pass. The same lifts ZOD-WHL-024's dependency on this task; ZOD-WHL-005 to 008 must still be Done before it starts.
- **D3. No screen wiring.** `WheelScreen` stays the canvas host. ZOD-WHL-025 places the readout below the wheel; the `/wheel` route stays a stub, so there is no on-device check.
- **D4. No new provider** (ARCH-3). The readout watches `wheelStateProvider.select((s) => s.pointerLongitude)`.
- **D5. "Within 3°"** is `degreesApart(body, pointer) <= 3`: inclusive, no tolerance (the aspect rule's convention). All bodies count, the node included. Chips are in `Body` order, so they do not reshuffle as the wheel turns.
- **D6. No body within 3°:** the heading stays and the chip row keeps one chip's height, with no new wording.
- **D7. Sizes by `ZodiannBreakpoint`:** degree 44 desktop, 38 tablet (`wheel.html`; MASTER gives no tablet value), 34 phone; sign name 26, phone 20; sign glyph 30 everywhere. The breakpoint is `ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width)`, as in `WheelScreen`, never the readout's own width.
- **D8. Sign glyph colour** is the sign's element colour (MASTER §7.3). The kit's hard-coded water colour is its Scorpio sample.
- **D9. The chip is a passive element**, not `ZodiannBodyChip` (a 34 px selectable control).
- **D10. A reading too wide for one line wraps:** the sign glyph and name move together to a second line and the degree keeps its size. A line that is still too wide on its own scales down (`FittedBox`, `BoxFit.scaleDown`): never a broken or clipped number.
- **D11. No live region.** Announcing the reading belongs to ZOD-WHL-013; a live region would speak on every drag frame.
- **D12. The centre dot** (kit `.hub`, radius 2.5, `accent`) is part of this task: `PointerLayer` draws it after the pointer, as the kit does.
- **Outside this task:** panel padding and the top rule around the readout (ZOD-WHL-025), the aspect legend (ZOD-WHL-008), the visible-bodies setting (ZOD-SET-006 and ZOD-SET-007; the caller passes only the bodies to show).

## Global Constraints

- Every command states its directory from the repository root; a `cd` does not carry between steps.
- All shell commands: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then call `"$D/flutter"` / `"$D/dart"`. Do not use `fvm.bat` (it can report exit 0 for a failed run). Run one package's tests at a time.
- Colours only from theme extensions; layout numbers only from `shared_ui/lib/src/theme/tokens/` (ARCH-7, guarded).
- Text styles derive from `ZodiannTextStyles` roles with `copyWith`; glyphs only from `ZodiannGlyphs`; sentence case.
- Copy is `kit.js` verbatim: `underPointer` = "Under the pointer" / "מתחת למחוג"; `within3` = "Within 3° of the pointer" / "בטווח 3° מהמחוג".
- The wheel drawing never mirrors (L-6). The readout follows the ambient direction; degree strings are `TextDirection.ltr`.
- Names via `signName` / `bodyName`; positions via `ZodiacPosition.fromLongitude(...).degreeMinute`.
- One provider per screen (ARCH-3); one canvas, no per-element widgets (ARCH-5).

## Review Focus

1. Phone width 320 with text scale 2.0, and the 201 px tablet column, at text scale 2.0 and with bold text: no overflow, the number stays whole (Task 4).
2. All 11 bodies within 3°: chips wrap and none is dropped (Task 4).
3. Pointer and body on opposite sides of 0°: counted by the short way (Task 3).
4. A longitude a hair below a sign boundary reads `29°59′` of the earlier sign, never `30°00′` (Task 4).
5. Hebrew: the digits, `°` and `′` keep their order and the rows read right to left (Task 4).

---

### Task 1: The pointer layer and centre dot

**Files:**
- Create: `packages/feature_wheel/lib/src/canvas/pointer_layer.dart`
- Modify: `packages/feature_wheel/lib/src/geometry/wheel_proportions.dart`, `lib/src/canvas/wheel_canvas.dart` (default layers), `lib/feature_wheel.dart` (export)
- Test: `test/canvas/pointer_layer_test.dart` (new), `test/geometry/wheel_proportions_test.dart`, `test/canvas/wheel_canvas_test.dart`

**Interfaces:**
- Produces: `final class PointerLayer implements WheelLayer { const PointerLayer(); }`; `WheelProportions` fields `pointerHalfWidth`, `pointerBaseRadius`, `pointerTipRadius`, `pointerLineStroke`, `hubRadius`.
- Default layers become `[SignRingLayer(), DegreeScaleLayer(), InnerDiscLayer(), PointerLayer()]`.

- [ ] **Step 1: Write the failing tests.**
  - Proportions, both tables: `pointerHalfWidth == 9/300`, `pointerBaseRadius == 330/300`, `pointerTipRadius == 312/300`, `pointerLineStroke == 1.5/300`, `hubRadius == 2.5/300`; each takes part in `==` / `hashCode` the way the file's existing tests check it; `pointerBaseRadius <= extentTop`.
  - Layer, with a recording canvas as in `degree_scale_layer_test.dart`, 644 × 656, centre (322, 334), expected values in literal kit units:
    - `draws the line across the sign band`: one `drawLine` from (322, 38) to (322, 102) desktop and (322, 112) compact; stroke 1.5, butt cap, colour `surfaces.accent`.
    - `draws the triangle above the rim`: one `drawPath`, fill, `accent`; bounds `Rect.fromLTRB(313, 4, 331, 22)`; contains (316, 6) and (322, 20), not (316, 20) or (314, 20).
    - `draws the centre dot`: after the triangle, one `drawCircle` at (322, 334), radius 2.5, fill, `accent`.
    - `never moves`: at pointer 0, 123.4, 227.05 and 359.9 the line's end points, the path's bounds and `contains` samples, the circle, and each paint's colour, style, stroke width and cap are the same (criterion 1; `Paint` and `Path` have no value equality).
    - `scales with R`: at 322 × 328 every coordinate, radius and the stroke are half.
    - `uses the theme accent`: graphite and porcelain each give their own `accent`.
    - Under `Locale('he')` through `pumpWheelCanvas(layers: const [PointerLayer()])`, the same calls.
  - Canvas: the default layers test expects 4 layers, `PointerLayer` last (rename the test to match).
- [ ] **Step 2: Run** in `packages/feature_wheel`: `"$D/flutter" test test/canvas/pointer_layer_test.dart test/geometry test/canvas/wheel_canvas_test.dart`. Expected: FAIL (`PointerLayer` and the fields are undefined).
- [ ] **Step 3: Implement.** The line runs on x = centre from `signBandOuter` to `signSeparatorInner` (already the kit's `rTick − 18`). The triangle is `(±pointerHalfWidth, pointerBaseRadius)` to `(0, pointerTipRadius)`, all above the centre. Draw the line, the triangle, then the dot at the centre (kit order). The layer ignores `context.pointerLongitude`.
- [ ] **Step 4: Run the same command.** Expected: PASS. Then the whole package: `"$D/flutter" test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-009): draw the fixed pointer and centre dot`

### Task 2: Pointer fidelity against the design kit

**Files:**
- Create: `tool/wheel/render_pointer_references.dart`, `packages/feature_wheel/test/fixtures/pointer/{pointer_<theme>_<table>.png, manifest.json, README.md}`, `packages/feature_wheel/test/canvas/pointer_fidelity_test.dart`

**Interfaces:** Consumes `PointerLayer`, `kit_reference.dart` (`renderReference`, `writeReferenceManifest`), `wheel_capture.dart`.

- [ ] **Step 1: Write the tool**, following `render_body_marker_references.dart`, with `filePrefix: 'pointer'` and hide CSS `svg.wheel > *:not(.pointer):not(.pointer-line):not(.hub) { display: none; }`. From the repository root, run `"$D/dart" run tool/wheel/render_pointer_references.dart`. Expected: four 644 × 656 PNGs and a manifest.
- [ ] **Step 2: Write the fidelity test**, following `body_markers_fidelity_test.dart` (manifest assertion included), layers `[PointerLayer()]`, pointer 227.05, both themes and tables. In the windows `Rect.fromLTRB(308, 0, 336, 28)` (triangle) and `Rect.fromLTRB(316, 36, 328, 116)` (line) and `Rect.fromLTRB(316, 328, 328, 340)` (dot), ink is a luminance difference above 25 from pixel (2, 2): both images have ink, and the ink bounding boxes agree within 1 px on each edge. Mean absolute difference over the three windows is at most a ceiling calibrated as round_up(worst × 1.5, 0.05), recorded in the README.
- [ ] **Step 3: Prove it can fail.** Temporarily set the line's end to `tickInnerEdge`; in `packages/feature_wheel` run `"$D/flutter" test test/canvas/pointer_fidelity_test.dart`; expected FAIL on the line box. Restore; expected PASS.
- [ ] **Step 4: Look** at the render beside `screens/01-zodiac-wheel_desktop_en_dark.png` (`WHEEL_PNG_DIR` set to the scratchpad).
- [ ] **Step 5: Commit** `test(ZOD-WHL-009): compare the pointer with the design kit`

### Task 3: The 3° rule, copy and tokens

**Files:**
- Create: `packages/feature_wheel/lib/src/readout/bodies_near_pointer.dart`, `test/readout/bodies_near_pointer_test.dart`
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (and generated files), `lib/src/theme/tokens/zodiann_dimensions.dart`, `test/theme/dimensions_test.dart`, `test/l10n/screen_copy_test.dart`; `packages/feature_wheel/lib/feature_wheel.dart`

**Interfaces — Produces:**
- `const double pointerOrbDegrees = 3;`
- `List<Body> bodiesNearPointer(Map<Body, double> longitudes, double pointerLongitude)` (D5).
- `ZodiannLocalizations.underPointer`, `.withinPointerOrb`.
- `ZodiannSize.readoutTablet` 38, `readoutGlyph` 30, `readoutSignName` 26, `readoutSignNamePhone` 20, `pointerChipHeight` 32, `pointerChipPaddingStart` 10, `pointerChipPaddingEnd` 12, `pointerChipGlyph` 15.

- [ ] **Step 1: Write the failing tests.**
  - Rule: `(sun: 103.0)` at 100.0 is near, `(sun: 103.0000001)` is not, `(sun: 97.0)` is; `(sun: 2.0)` at 359.0 and `(sun: 358.0)` at 1.0 are near, `2.0000001` at 359.0 is not; a map inserted node, moon, sun returns `[sun, moon, node]`; an empty map returns `[]`; a NaN longitude throws `ArgumentError`.
  - Copy: add `'underPointer'` and `'within3'` to `_keys` in `screen_copy_test.dart` (extend its header comment).
  - Tokens: add the eight values to the size map in `dimensions_test.dart`, and check them against `wheel.html`: `.readout .big .glyph` 30, `.readout .big .sname` 26 via `--fs-2xl`, tablet `.readout .big` 38, phone `.sname` 20, `.near .chip` height 32 and `padding-inline: 10px 12px`, `.near .chip .glyph` 15. `.readout .big` occurs three times: read 38 from inside the `max-width: 1100px` block, and the phone `.sname` 20 from inside the `max-width: 700px` block.
- [ ] **Step 2: Run** `"$D/flutter" test test/readout` in `packages/feature_wheel`, and `"$D/flutter" test test/l10n/screen_copy_test.dart test/theme/dimensions_test.dart` in `packages/shared_ui`. Expected: FAIL (undefined names).
- [ ] **Step 3: Implement.** ARB entries with descriptions naming the kit key; run `"$D/flutter" gen-l10n` in `packages/shared_ui`.
- [ ] **Step 4: Run the same tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-009): add the 3° rule, readout copy and sizes`

### Task 4: The readout widget

**Files:**
- Create: `packages/feature_wheel/lib/src/readout/under_pointer_readout.dart`, `lib/src/readout/pointer_chip.dart`, `test/readout/under_pointer_readout_test.dart`, `test/support/readout_harness.dart`
- Modify (tests): `test/support/load_wheel_fonts.dart` (add a loader for `IBMPlexSans-Light.ttf` and `IBMPlexSansHebrew-Light.ttf`; the degree is weight 300)
- Modify: `lib/src/canvas/sign_element.dart`, `lib/src/canvas/sign_ring_layer.dart`, `lib/feature_wheel.dart`

**Interfaces:**
- Consumes: Task 3; `ZodiannGlyphs.signs[sign.index]`, `ZodiannGlyphs.body(body)`.
- Produces: `class UnderPointerReadout extends ConsumerWidget { const UnderPointerReadout({super.key, required this.longitudes}); final Map<Body, double> longitudes; }`
- `class PointerChip extends StatelessWidget { const PointerChip({super.key, required this.body, required this.longitude}); }` (package-private: not exported). Real chips carry `ValueKey(body)`.
- `Color elementColor(ZodiacColors colors, ZodiacElement element)` in `sign_element.dart`, replacing `SignRingLayer._elementColor`.
- The reading's degree, glyph and name carry `ValueKey('readout-degree')`, `ValueKey('readout-glyph')` and `ValueKey('readout-sign')`; tests read the reading through these keys, never by its string (a chip can show the same one).

**Layout** (a start-aligned, min-height `Column`):
1. `underPointer` heading: `label` role, weight 400, `text2`. Gap `s1`.
2. The reading, inside a `LayoutBuilder`. Measure the three texts with `TextPainter` (each style built as `Text` builds it: merged into `DefaultTextStyle`, plus `FontWeight.bold` when `MediaQuery.boldTextOf`, the `MediaQuery` letter-spacing and word-spacing overrides (`maybeLetterSpacingOverrideOf`, `maybeWordSpacingOverrideOf`) and `MediaQuery.textScalerOf`; dispose each painter). If their widths plus two `s3` fit the maximum width: one min-width, alphabetic-baseline `Row`, spacing `s3`, in a `FittedBox` (`scaleDown`, `AlignmentDirectional.centerStart`) so that a residual mismatch scales instead of overflowing. Otherwise (D10): a start-aligned `Column`, gap `s1`, of the degree, then the glyph and name in a baseline `Row` (spacing `s3`), each line in a `FittedBox` (`scaleDown`, `AlignmentDirectional.centerStart`). The parts: degree (`displayReadout` / `displayReadoutPhone`, tablet = `displayReadout` at `readoutTablet` keeping its tracking ratio; `textDirection: ltr`), sign glyph (`glyph` role, `readoutGlyph`, element colour, excluded from semantics), sign name (`body` role at `readoutSignName` / `readoutSignNamePhone`, tracking −0.01 em, height 1, `text2`).
3. Gap `s4`, `withinPointerOrb` heading (as 1), gap `s2`.
4. `Wrap`, spacing and run spacing `s2`, one `PointerChip` per near body. With none: one `PointerChip(body: Body.sun, longitude: 0)` inside `Visibility(visible: false, maintainSize: true, maintainAnimation: true, maintainState: true)`, unkeyed (D6).

**Chip:** at least `pointerChipHeight` high (grows with text); `bgRaised` fill, 1 px `line` border, `ZodiannRadius.chip`; directional padding `pointerChipPaddingStart` / `End` on the bordered `Container`, which adds the 1 px border itself (the `ZodiannBodyChip` pattern); a min-width `Row`, spacing `s2`: glyph (`pointerChipGlyph`, body colour, excluded from semantics), name (`small`, `Flexible`, ellipsis), position (`small`, `text2`, `textDirection: ltr`). Merged semantics.

- [ ] **Step 1: Write the harness and failing tests.** The harness mounts the readout in a `ProviderScope` and a themed `MaterialApp` set up as `pumpWheelCanvas` is (delegates, `withZodiannScript`), with locale, brightness, text scale, `boldText` and `longitudes` (default `const {}`); the readout sits in a `Material`, aligned top-start. `size` (default 1200 × 1000) sets `tester.view.physicalSize` at device pixel ratio 1, as `pumpWheelScreen` does (not `pumpWheelCanvas`'s fixed 1600 view); an optional `boxWidth` narrows the readout's box. `setUpAll` loads the Regular, Light, SemiBold (`loadWheelBodyFonts`) and glyph fonts, so widths are real, bold ones included. Fixture: sun 227.05, moon 228.69, mercury 216.20.
  - `reads the position under the pointer`: at 228.0 the keyed reading is `18°00′`, `ZodiannGlyphs.signs[7]`, `Scorpio`; both headings show.
  - `lists the bodies within 3°`: at 228.0, chips sun then moon with `Sun` `17°03′` and `Moon` `18°41′`; no mercury chip.
  - `updates as the pointer longitude changes` (criteria 2 in part, 3): `setPointerLongitude(216.0)` then pump: the reading is `6°00′`, only the mercury chip (`6°11′`); `setPointerLongitude(100)`: no keyed chip.
  - `crosses the threshold`: moon at 103.0, pointer 100.0 shows it; pointer 99.999 removes it; back to 100.0 restores it.
  - `updates when the longitudes change`: re-pump with the moon moved away.
  - `keeps its height with no chip`: the readout's height is equal with one chip and with none, at text scale 1.0 and 2.0; `find.bySemanticsLabel(RegExp('Sun'))` finds nothing with no near body and exactly one node with the sun chip shown (positive control).
  - `a chip is one semantics node`: its label contains `Sun` and `17°03′` and not the body glyph; no label in the readout contains the sign glyph.
  - `rounds down at a sign boundary`: pointer 29.9999999, the reading is `29°59′` and `Aries`.
  - `sizes by breakpoint`: widths 1100 / 1099 / 700 / 699 give degree font 44 / 38 / 38 / 34 and name 26 / 26 / 26 / 20; glyph 30 at all; view 1099 with `boxWidth` 250 still gives 38.
  - `wraps the sign under the degree`: view 900, `boxWidth` 201, pointer 257.05 (Sagittarius): the name's top is at or below the degree's bottom, the glyph and name share a line, and `getRect` of the degree has the width of `getSize` (not scaled); at view 1200, unboxed, all three share one line.
  - `wraps under bold text`: view 900, `boxWidth` 250, pointer 228.0: with `boldText: true` the name is below the degree and there is no exception; with `boldText: false` all three share one line. Confirm in the RED/GREEN run that 250 separates the two cases.
  - `scales a line that cannot fit`: view 900, `boxWidth` 201, text scale 2.0, pointer 257.05, `longitudes` `{Body.mercury: 257.05}`, en and he: no exception; the degree's `getRect` width is less than its `getSize` width; the three reading parts and the mercury chip lie inside the readout.
  - `colours`: glyph is `zodiac.water` for Scorpio and `zodiac.fire` for Aries; chip glyph is the body colour; fill and border are `bgRaised` / `line`; both themes.
  - `Hebrew`: `מתחת למחוג`, `בטווח 3° מהמחוג`, `עקרב`, `שמש`; the degree `Text`s have `textDirection` ltr and the string `17°03′`; the degree is right of the sign name; the sun chip is right of the moon chip.
  - `320 wide at text scale 2.0` (en and he): no exception; the degree is one line; the global rects of the three reading parts lie inside the readout.
  - `all 11 bodies at 100.0`: 11 keyed chips in `Body` order, on more than one run at 360 wide, no exception.
  - `adds no provider of its own`: the observer pattern of `wheel_screen_test.dart` records only `wheelStateProvider`.
- [ ] **Step 2: Run** in `packages/feature_wheel`: `"$D/flutter" test test/readout`. Expected: FAIL (widgets undefined).
- [ ] **Step 3: Move `_elementColor` to `elementColor`**, then implement the chip and the readout.
- [ ] **Step 4: Run** in `packages/feature_wheel`: `"$D/flutter" test`. Expected: PASS, sign ring tests included.
- [ ] **Step 5: Compare by eye.** Add an opt-in render test (`WHEEL_PNG_DIR`, as in `wheel_screen_test.dart`, with the same fonts) and compare with the readout in the desktop `en_dark` and `he_dark` screens and the mobile `he_dark` one.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-009): add the under-the-pointer readout`

### Task 5: Verify, review and record

- [ ] **Step 1: Verify**, one command at a time: `"$D/flutter" test` in `feature_wheel`, `shared_ui`, then `apps/astro_mobile`; `"$D/dart" test test/architecture` at the root; `"$D/dart" run melos run lint`. Expected: all exit 0.
- [ ] **Step 2: Independent whole-branch review** (`requesting-code-review`), scoped to the implementation; resolve important findings test-first; rerun the affected checks.
- [ ] **Step 3: Record** (D2):
  - ZOD-WHL-009 task file and `TASKS.md`: status In Progress; tick criteria 1 and 3; note what closes criterion 2 and the downstream start condition (D2); write D1, D6, D7, D10 and D12 into its Notes as decisions.
  - Task notes:
    - **WHL-010:** closes the drag half of criterion 2 with a host widget test: the draggable wheel and `UnderPointerReadout` under one `ProviderScope`, the text changing during a drag. If ZOD-WHL-017's playback test already exists, tick ZOD-WHL-009 criterion 2 and set it Done. Chips wrapping to a second row change the readout's height.
    - **WHL-017:** the same for playback. If ZOD-WHL-010's drag test already exists, tick ZOD-WHL-009 criterion 2 and set it Done; otherwise leave it to ZOD-WHL-010.
    - **WHL-014:** compute one `Map<Body, double>` of the successful positions, feed `BodyMarkersLayer` from it, and keep it where the screen layout can pass it to `UnderPointerReadout(longitudes:)`; the readout is not mounted until WHL-025 unless this task mounts it. Keep `PointerLayer` last in the layers. A body with no position has no chip, so show the failure.
    - **WHL-025:** pass WHL-014's map to the readout and test that a chip appears on the assembled screen. Kit padding 20 / 24 / 24 with a `line-soft` top rule, a 250 column on tablet, 16 on phone; legend beside or below. The readout uses a `LayoutBuilder`: no intrinsic-sizing parent.
    - **WHL-018:** `bodiesNearPointer` can return several bodies while the table selects one row: decide which.
    - **WHL-013:** the readout is not a live region.
    - **WHL-024:** this task no longer blocks it once its code, tests and review pass; ZOD-WHL-005 to 008 must still be Done. The pointer and centre dot are already drawn from `WheelProportions`.
  - `docs/PROGRESS.md`: current task, decisions, verification evidence, Git state, the start condition under Blockers, next recommendation.
- [ ] **Step 4: Commit, push, open the PR** per the workflow.

## Risks

- **Criterion 2 is only partly shown** until drag and playback exist (D2).
- **Nothing is visible in the app** until ZOD-WHL-025 routes the wheel, so there is no device check.
- **Chrome is needed once** to render the references (Task 2), as for the earlier wheel layers.

## Execution

Sequential, in this session: the tasks share `feature_wheel`'s exports and build on each other.

## Plan review

**Round 1** (commit `f7ba9fe`): verdict "needs user decision"; no Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The hidden-chip semantics test could not fail | Applied |
| I2 | Important | Reading tests could match the sun chip instead | Applied (keys, off-body pointers) |
| I3 | Important | The breakpoint width and harness view were unstated | Applied (D7, harness) |
| I4 | Important | The longitudes could be left unwired | Applied (required parameter, WHL-014 / 025 notes) |
| M1–M8 | Minor | Triangle samples, paint comparison, chip border, kit blocks, directories, Light font, closing evidence, setting owner | All applied |
| U1 | Decision | The centre dot had no owner | Settled: drawn here (D12) |
| U2 | Decision | Scale-down shrank the degree in the tablet column | Settled: the sign wraps (D10) |
| U3 | Decision | WHL-024 was missing from the start condition | Settled: added (D2) |

**Round 2** (focused, `f7ba9fe..2cf264f`): verdict "approve after corrections"; no Critical finding; all round 1 findings confirmed applied.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The wrap measurement differed from what `Text` draws (bold text) | Applied (measurement, safety `FittedBox`, test) |
| I2 | Important | The scale-down fallback had no test | Applied |
| I3 | Important | Criterion 2 could be ticked with the drag half missing | Applied (second to finish ticks it) |
| I4 | Important | The WHL-024 wording implied it could start after this task alone | Applied (WHL-005 to 008 still required) |
| M1, M2 | Minor | Hebrew layer test layers; harness size and `Material` | Applied |

The round 2 corrections were not re-reviewed (two rounds per cycle).

Open items: none.
