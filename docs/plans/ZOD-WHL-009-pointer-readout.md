# ZOD-WHL-009 Fixed pointer and "under the pointer" readout: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Draw the fixed pointer on the wheel and build the readout that shows the position under it, with a chip for each body within 3°.

**Architecture:** The pointer is a `const` `WheelLayer` painted last by the one wheel painter. The readout is a widget in `feature_wheel` that watches the screen's one provider for the pointer longitude and takes the body longitudes as an input. Which bodies are near is a pure function.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`ZodiacPosition`, `degreesApart`), `shared_ui` (tokens, text roles, `ZodiannLocalizations`).

**Spec:** `assets/zodiann-specification.md` WH-7, WH-15 (position format); `design-reference/zodiann/MASTER.md` §6, §7.2, §7.3; `_source/kit.js` `wheelSVG` and `T` strings; `_source/kit.css` `.wheel .pointer*`, `.num`; `_source/wheel.html` `.readout`, `.near`; task file `docs/development/zodiac-wheel/ZOD-WHL-009-implement-the-fixed-pointer-and-under-the-pointer-readout.md`.

## Decisions

- **D1. Positions are an input.** `UnderPointerReadout` takes `Map<Body, double> longitudes` (default empty). ZOD-WHL-014 computes and passes them. No sample positions in shipped code.
- **D2. Task state after this plan: In Progress.** Criteria 1 and 3 are verified here. Criterion 2 ("drag or playback") stays open: ZOD-WHL-010 closes the drag half and ZOD-WHL-017 the playback half. ZOD-WHL-010, 014 and 018 may start once this task's implementation, host tests and independent code review pass.
- **D3. No screen wiring.** `WheelScreen` stays the canvas host. ZOD-WHL-025 places the readout below the wheel; the `/wheel` route stays a stub, so there is no on-device check.
- **D4. No new provider** (ARCH-3). The readout watches `wheelStateProvider.select((s) => s.pointerLongitude)`.
- **D5. "Within 3°"** is `degreesApart(body, pointer) <= 3`: inclusive, no tolerance (the aspect rule's convention). All bodies count, the node included. Chips are in `Body` order, so they do not reshuffle as the wheel turns.
- **D6. No body within 3°:** the heading stays and the chip row keeps one chip's height, with no new wording.
- **D7. Sizes by `ZodiannBreakpoint`:** degree 44 desktop, 38 tablet (`wheel.html`; MASTER gives no tablet value), 34 phone; sign name 26, phone 20; sign glyph 30 everywhere.
- **D8. Sign glyph colour** is the sign's element colour (MASTER §7.3). The kit's hard-coded water colour is its Scorpio sample.
- **D9. The chip is a passive element**, not `ZodiannBodyChip` (a 34 px selectable control).
- **D10. A reading too wide for its space scales down** (`FittedBox`, `BoxFit.scaleDown`): never a broken or clipped number.
- **D11. No live region.** Announcing the reading belongs to ZOD-WHL-013; a live region would speak on every drag frame.
- **Outside this task:** panel padding and the top rule around the readout (ZOD-WHL-025), the aspect legend (ZOD-WHL-008), the visible-bodies setting (the caller passes only the bodies to show).

## Global Constraints

- All shell commands: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then call `"$D/flutter"` / `"$D/dart"`. Do not use `fvm.bat` (it can report exit 0 for a failed run). Run one package's tests at a time.
- Colours only from theme extensions; layout numbers only from `shared_ui/lib/src/theme/tokens/` (ARCH-7, guarded).
- Text styles derive from `ZodiannTextStyles` roles with `copyWith`; glyphs only from `ZodiannGlyphs`; sentence case.
- Copy is `kit.js` verbatim: `underPointer` = "Under the pointer" / "מתחת למחוג"; `within3` = "Within 3° of the pointer" / "בטווח 3° מהמחוג".
- The wheel drawing never mirrors (L-6). The readout follows the ambient direction; degree strings are `TextDirection.ltr`.
- Names via `signName` / `bodyName`; positions via `ZodiacPosition.fromLongitude(...).degreeMinute`.
- One provider per screen (ARCH-3); one canvas, no per-element widgets (ARCH-5).

## Review Focus

1. Phone width 320 with text scale 2.0: no overflow, the number stays whole (Task 4).
2. All 11 bodies within 3°: chips wrap and none is dropped (Task 4).
3. Pointer and body on opposite sides of 0°: counted by the short way (Task 3).
4. A longitude a hair below a sign boundary reads `29°59′` of the earlier sign, never `30°00′` (Task 4).
5. Hebrew: the digits, `°` and `′` keep their order and the rows read right to left (Task 4).

---

### Task 1: The pointer layer

**Files:**
- Create: `packages/feature_wheel/lib/src/canvas/pointer_layer.dart`
- Modify: `packages/feature_wheel/lib/src/geometry/wheel_proportions.dart`, `lib/src/canvas/wheel_canvas.dart` (default layers), `lib/feature_wheel.dart` (export)
- Test: `test/canvas/pointer_layer_test.dart` (new), `test/geometry/wheel_proportions_test.dart`, `test/canvas/wheel_canvas_test.dart`

**Interfaces:**
- Produces: `final class PointerLayer implements WheelLayer { const PointerLayer(); }`; `WheelProportions` fields `pointerHalfWidth`, `pointerBaseRadius`, `pointerTipRadius`, `pointerLineStroke`.
- Default layers become `[SignRingLayer(), DegreeScaleLayer(), InnerDiscLayer(), PointerLayer()]`.

- [ ] **Step 1: Write the failing tests.**
  - Proportions, both tables: `pointerHalfWidth == 9/300`, `pointerBaseRadius == 330/300`, `pointerTipRadius == 312/300`, `pointerLineStroke == 1.5/300`; each takes part in `==` / `hashCode` the way the file's existing tests check it; `pointerBaseRadius <= extentTop`.
  - Layer, with a recording canvas as in `degree_scale_layer_test.dart`, 644 × 656, centre (322, 334), expected values in literal kit units:
    - `draws the line across the sign band`: one `drawLine` from (322, 38) to (322, 102) desktop and (322, 112) compact; stroke 1.5, butt cap, colour `surfaces.accent`.
    - `draws the triangle above the rim`: one `drawPath`, fill, `accent`; bounds `Rect.fromLTRB(313, 4, 331, 22)`; contains (322, 20), not (314, 20).
    - `never moves`: the recorded calls (coordinates, paints) are equal at pointer 0, 123.4, 227.05 and 359.9 (criterion 1).
    - `scales with R`: at 322 × 328 every coordinate and the stroke are half.
    - `uses the theme accent`: graphite and porcelain each give their own `accent`.
    - Under `Locale('he')` through `pumpWheelCanvas`, the same calls.
  - Canvas: the default layers test expects 4 layers, `PointerLayer` last (rename the test to match).
- [ ] **Step 2: Run** `cd packages/feature_wheel && "$D/flutter" test test/canvas/pointer_layer_test.dart test/geometry test/canvas/wheel_canvas_test.dart`. Expected: FAIL (`PointerLayer` and the fields are undefined).
- [ ] **Step 3: Implement.** The line runs on x = centre from `signBandOuter` to `signSeparatorInner` (already the kit's `rTick − 18`). The triangle is `(±pointerHalfWidth, pointerBaseRadius)` to `(0, pointerTipRadius)`, all above the centre. Draw the line, then the triangle (kit order). The layer ignores `context.pointerLongitude`.
- [ ] **Step 4: Run the same command.** Expected: PASS. Then the whole package: `"$D/flutter" test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-009): draw the fixed pointer`

### Task 2: Pointer fidelity against the design kit

**Files:**
- Create: `tool/wheel/render_pointer_references.dart`, `packages/feature_wheel/test/fixtures/pointer/{pointer_<theme>_<table>.png, manifest.json, README.md}`, `packages/feature_wheel/test/canvas/pointer_fidelity_test.dart`

**Interfaces:** Consumes `PointerLayer`, `kit_reference.dart` (`renderReference`, `writeReferenceManifest`), `wheel_capture.dart`.

- [ ] **Step 1: Write the tool**, following `render_body_marker_references.dart`, with `filePrefix: 'pointer'` and hide CSS `svg.wheel > *:not(.pointer):not(.pointer-line) { display: none; }`. Run `"$D/dart" run tool/wheel/render_pointer_references.dart`. Expected: four 644 × 656 PNGs and a manifest.
- [ ] **Step 2: Write the fidelity test**, following `body_markers_fidelity_test.dart` (manifest assertion included), layers `[PointerLayer()]`, pointer 227.05, both themes and tables. In the windows `Rect.fromLTRB(308, 0, 336, 28)` (triangle) and `Rect.fromLTRB(316, 36, 328, 116)` (line), ink is a luminance difference above 25 from pixel (2, 2): both images have ink, and the ink bounding boxes agree within 1 px on each edge. Mean absolute difference over the two windows is at most a ceiling calibrated as round_up(worst × 1.5, 0.05), recorded in the README.
- [ ] **Step 3: Prove it can fail.** Temporarily set the line's end to `tickInnerEdge`; run `"$D/flutter" test test/canvas/pointer_fidelity_test.dart`; expected FAIL on the line box. Restore; expected PASS.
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
  - Tokens: add the eight values to the size map in `dimensions_test.dart`, and check them against `wheel.html`: `.readout .big .glyph` 30, `.readout .big .sname` 26 via `--fs-2xl`, tablet `.readout .big` 38, phone `.sname` 20, `.near .chip` height 32 and `padding-inline: 10px 12px`, `.near .chip .glyph` 15.
- [ ] **Step 2: Run** `test/readout` in `feature_wheel`, and `test/l10n/screen_copy_test.dart test/theme/dimensions_test.dart` in `shared_ui`. Expected: FAIL (undefined names).
- [ ] **Step 3: Implement.** ARB entries with descriptions naming the kit key; run `"$D/flutter" gen-l10n` in `packages/shared_ui`.
- [ ] **Step 4: Run the same tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-009): add the 3° rule, readout copy and sizes`

### Task 4: The readout widget

**Files:**
- Create: `packages/feature_wheel/lib/src/readout/under_pointer_readout.dart`, `lib/src/readout/pointer_chip.dart`, `test/readout/under_pointer_readout_test.dart`, `test/support/readout_harness.dart`
- Modify: `lib/src/canvas/sign_element.dart`, `lib/src/canvas/sign_ring_layer.dart`, `lib/feature_wheel.dart`

**Interfaces:**
- Consumes: Task 3; `ZodiannGlyphs.signs[sign.index]`, `ZodiannGlyphs.body(body)`.
- Produces: `class UnderPointerReadout extends ConsumerWidget { const UnderPointerReadout({super.key, this.longitudes = const {}}); final Map<Body, double> longitudes; }`
- `class PointerChip extends StatelessWidget { const PointerChip({super.key, required this.body, required this.longitude}); }` (package-private: not exported). Real chips carry `ValueKey(body)`.
- `Color elementColor(ZodiacColors colors, ZodiacElement element)` in `sign_element.dart`, replacing `SignRingLayer._elementColor`.

**Layout** (a start-aligned, min-height `Column`):
1. `underPointer` heading: `label` role, weight 400, `text2`. Gap `s1`.
2. `FittedBox` (`scaleDown`, `AlignmentDirectional.centerStart`) around a min-width, alphabetic-baseline `Row`, spacing `s3`: degree (`displayReadout` / `displayReadoutPhone`, tablet = `displayReadout` at `readoutTablet` keeping its tracking ratio; `textDirection: ltr`), sign glyph (`glyph` role, `readoutGlyph`, element colour, excluded from semantics), sign name (`body` role at `readoutSignName` / `readoutSignNamePhone`, tracking −0.01 em, height 1, `text2`).
3. Gap `s4`, `withinPointerOrb` heading (as 1), gap `s2`.
4. `Wrap`, spacing and run spacing `s2`, one `PointerChip` per near body. With none: one `PointerChip` inside `Visibility(visible: false, maintainSize: true, maintainAnimation: true, maintainState: true)`, unkeyed (D6).

**Chip:** at least `pointerChipHeight` high (grows with text); `bgRaised` fill, 1 px `line` border, `ZodiannRadius.chip`; directional padding `pointerChipPaddingStart` / `End` plus `hairline` (the kit's padding is inside the border); a min-width `Row`, spacing `s2`: glyph (`pointerChipGlyph`, body colour, excluded from semantics), name (`small`, `Flexible`, ellipsis), position (`small`, `text2`, `textDirection: ltr`). Merged semantics.

- [ ] **Step 1: Write the harness and failing tests.** The harness mounts the readout in a `ProviderScope` and a themed `MaterialApp` set up as `pumpWheelCanvas` is (delegates, `withZodiannScript`), with size, locale, brightness, text scale and `longitudes`. Fixture: sun 227.05, moon 228.69, mercury 216.20.
  - `reads the position under the pointer`: at 227.05 shows `17°03′`, `ZodiannGlyphs.signs[7]`, `Scorpio`, both headings.
  - `lists the bodies within 3°`: chips sun then moon with `Sun` `17°03′` and `Moon` `18°41′`; no mercury chip.
  - `updates as the pointer longitude changes` (criteria 2 in part, 3): `setPointerLongitude(216.20)` then pump: `6°11′`, only the mercury chip; `setPointerLongitude(100)`: no keyed chip.
  - `crosses the threshold`: moon at 103.0, pointer 100.0 shows it; pointer 99.999 removes it; back to 100.0 restores it.
  - `updates when the longitudes change`: re-pump with the moon moved away.
  - `keeps its height with no chip`: the readout's height is equal with one chip and with none, at text scale 1.0 and 2.0; the hidden chip has no semantics node (`find.bySemanticsLabel` finds no "Sun").
  - `rounds down at a sign boundary`: pointer 29.9999999 reads `29°59′` and `Aries`.
  - `sizes by breakpoint`: widths 1100 / 1099 / 700 / 699 give degree font 44 / 38 / 38 / 34 and name 26 / 26 / 26 / 20; glyph 30 at all.
  - `colours`: glyph is `zodiac.water` for Scorpio and `zodiac.fire` for Aries; chip glyph is the body colour; fill and border are `bgRaised` / `line`; both themes.
  - `Hebrew`: `מתחת למחוג`, `בטווח 3° מהמחוג`, `עקרב`, `שמש`; the degree `Text`s have `textDirection` ltr and the string `17°03′`; the degree is right of the sign name; the sun chip is right of the moon chip.
  - `320 wide at text scale 2.0` (en and he): no exception; the degree is one line; all of the reading lies inside the readout.
  - `all 11 bodies at 100.0`: 11 keyed chips in `Body` order, on more than one run at 360 wide, no exception.
  - `adds no provider of its own`: the observer pattern of `wheel_screen_test.dart` records only `wheelStateProvider`.
- [ ] **Step 2: Run** `"$D/flutter" test test/readout`. Expected: FAIL (widgets undefined).
- [ ] **Step 3: Move `_elementColor` to `elementColor`**, then implement the chip and the readout.
- [ ] **Step 4: Run** `"$D/flutter" test`. Expected: PASS, sign ring tests included.
- [ ] **Step 5: Compare by eye.** Add an opt-in render test (`WHEEL_PNG_DIR`, as in `wheel_screen_test.dart`, with `loadWheelTextFonts` / `loadWheelGlyphFonts`) and compare with the readout in the desktop `en_dark` and `he_dark` screens and the mobile `he_dark` one.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-009): add the under-the-pointer readout`

### Task 5: Verify, review and record

- [ ] **Step 1: Verify**, one command at a time: `"$D/flutter" test` in `feature_wheel`, `shared_ui`, then `apps/astro_mobile`; `"$D/dart" test test/architecture` at the root; `"$D/dart" run melos run lint`. Expected: all exit 0.
- [ ] **Step 2: Independent whole-branch review** (`requesting-code-review`), scoped to the implementation; resolve important findings test-first; rerun the affected checks.
- [ ] **Step 3: Record** (D2):
  - ZOD-WHL-009 task file and `TASKS.md`: status In Progress; tick criteria 1 and 3; note what closes criterion 2 and the downstream start condition.
  - Task notes: **WHL-010** (closes the drag half of criterion 2; chips wrapping to a second row change the readout's height during a drag), **WHL-017** (closes the playback half), **WHL-014** (pass the longitudes to `UnderPointerReadout`; keep `PointerLayer` last when adding `BodyMarkersLayer`; a body with no position has no chip, so show the failure), **WHL-025** (place the readout; kit padding 20 / 24 / 24 with a `line-soft` top rule, 250 column on tablet, 16 on phone; legend beside or below), **WHL-018** (`bodiesNearPointer` can return several bodies while the table selects one row: decide which), **WHL-013** (the readout is not a live region).
  - `docs/PROGRESS.md`: current task, decisions, verification evidence, Git state, the start condition under Blockers, next recommendation.
- [ ] **Step 4: Commit, push, open the PR** per the workflow.

## Risks

- **Criterion 2 is only partly shown** until drag and playback exist (D2).
- **Nothing is visible in the app** until ZOD-WHL-025 routes the wheel, so there is no device check.
- **Chrome is needed once** to render the references (Task 2), as for the earlier wheel layers.

## Execution

Sequential, in this session: the tasks share `feature_wheel`'s exports and build on each other.

## Open items

- **The centre dot.** The kit draws a small `accent` dot (radius 2.5) at the wheel's centre, right after the pointer, and it shows in the screens. No task owns it and this plan does not draw it.
