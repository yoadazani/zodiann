# ZOD-WHL-008 Aspect legend: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the small legend that names the three chord colours, and the readout block that places it beside the "Under the pointer" readout on desktop and below it on tablet and phone.

**Architecture:** `AspectLegend` is a stateless widget in `feature_wheel/lib/src/readout/`. It reads colours from the `AspectColors` theme extension (`colorFor`, the mapping the chords use) and names from `ZodiannLocalizations.aspectName`. `WheelReadoutPanel` composes `UnderPointerReadout` and `AspectLegend` and owns only the beside/below arrangement. No new provider, no canvas change.

**Tech Stack:** Flutter, `shared_ui` (tokens, `AspectColors`, text roles, `ZodiannLocalizations`), `feature_wheel`.

**Spec:** WH-6; `design-reference/zodiann/DESIGN_DECISIONS.md` D7; `MASTER.md` §7.1, §7.3; `_source/wheel.html` (`.asp-legend`, `.readout`, the 1100 px and phone media rules); `_source/kit.js` strings `conj`, `sextile`, `trine`, `sq`, `opp`; screens `design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png`, `design-reference/zodiann/responsive/mobile/zodiac-wheel_mobile_*`, `design-reference/zodiann/responsive/tablet/zodiac-wheel_tablet_*` (tablet and tablet-landscape included, since D5 adds tablet behaviour); task file `docs/development/zodiac-wheel/ZOD-WHL-008-build-the-aspect-legend.md`.

## Decisions

- **D1. Three rows, colours from `AspectColors.colorFor`** (task note from ZOD-ASP-001): `conjunction` (amber), `sextile` (shared with `trine`, turquoise), `square` (shared with `opposition`, red). The legend never hard-codes a colour, so it cannot drift from the chords.
- **D2. Labels are the existing aspect names** (`aspectName`, EN and HE, which are the kit's `conj`, `sextile`, `trine`, `sq`, `opp`). The two paired rows join their names with one new ARB string `aspectLegendPair` = `{first}, {second}` (kit: `${T('sextile')}, ${T('trine')}`), so the separator is translatable and no literal sits in code. Order is the kit's: Sextile before Trine, Square before Opposition.
- **D3. The swatch** is an 18 × 2 px line (kit `i`: width 18, `border-top: 2px`), 8 px before the text, in the row's colour at full opacity (the kit's swatch is opaque; the chords are 90 %). Text is the `label` role at 12 px with `fontWeight: w400` and `surfaces.text2` (the kit inherits weight 400; the role is 500, as `UnderPointerReadout` also overrides), no wrap. Row gap 6. Sizes become `ZodiannSize.aspectLegend*` tokens (ARCH-7); the 8 px gap is `ZodiannSpace.s2`.
- **D4. Internal layout by `ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width)`**, never the widget's own width (the readout's rule): desktop and tablet stack the three rows in one column; phone puts them in three equal columns (kit `grid-template-columns: 1fr 1fr 1fr`). On a phone, if the widest label does not fit its third at the current text scale, the legend falls back to the stacked column, so no label is clipped or scaled. The fit test builds the effective style exactly as `Text` does (role style with weight 400 and colour, merged with `FontWeight.bold` when `MediaQuery.boldTextOf`), measures with `TextPainter(textScaler: MediaQuery.textScalerOf(context), textDirection: Directionality.of(context))`, and compares with `(maxWidth - 2 * columnGap) / 3 - swatchWidth - s2`. Only the phone branch reads `constraints.maxWidth`: on desktop the legend is a non-flex `Row` child and `maxWidth` is unbounded. The swatch sits at the row's start, so the legend mirrors in Hebrew with the page (the kit's legend is ordinary DOM; only the wheel drawing never mirrors, L-6).
- **D5. `WheelReadoutPanel({required longitudes})` owns the placement.** Desktop: a row, readout filling the space, legend at the end, bottom-aligned with the readout (kit `align-items: end`, gap 20). Tablet and phone: a column, legend below the readout, gap 20 on tablet (kit gap s5) and 16 on phone (s4). On phone the legend stretches to the block's full width through the Column's `crossAxisAlignment: stretch`, not a fixed width (the kit grid, so the thirds are equal); on tablet it is start-aligned at its content width. **Owner decision (2026-12-06): this task owns the placement block.** The tablet readout column is 250 px wide in the kit, so the stacked legend is what fits there. **Outside this task, and stays with ZOD-WHL-025:** the panel padding (20 / 24 / 24, 16 on phone), the `line-soft` top rule and start rule, the 250 px column, and mounting the block on the screen. This resolves a seam in the task files: ZOD-WHL-008 says "responsive placement"; ZOD-WHL-025's note says "the legend beside or below". The block makes 008's criterion 2 testable without the screen; 025 then places one widget.
- **D6. Not a live region, no tap target.** The legend is static text; each row is one `Semantics(label: ..., excludeSemantics: true)` ("Sextile, Trine"), the swatch inside the excluded subtree, so a row is one node. Colour is never the only carrier of meaning (NFR-X4): the names are text.
- **D7. Task state after this plan: Done (host)** if both criteria are verified at widget and reference-measurement level, as ZOD-WHL-007 was. The on-device check waits for ZOD-WHL-025 (the legend is not on a screen yet); a note is written in its task file.
- **Outside this task:** the chord drawing (ZOD-WHL-007), the readout itself (ZOD-WHL-009), the orbs setting (ZOD-ASP-002).

## Global Constraints

- Every command states its directory from the repository root; a `cd` does not carry between steps.
- Shell: `D="$HOME/fvm/versions/3.50.0/bin"; export PATH="$D:$PATH"`, then call `"$D/flutter"` / `"$D/dart"`. Do not use `fvm.bat`. Run one package's tests at a time.
- Colours only from theme extensions; layout numbers only from `shared_ui/lib/src/theme/tokens/` (ARCH-7, guarded). Text styles from `ZodiannTextStyles` roles with `copyWith`. Sentence case.
- Hebrew strings are the design's (`kit.js`); add both ARB files together.

## Review Focus

1. Large text on a phone (320 px wide, scale 2.0, bold): all three labels whole, no overflow, fallback to the column (Task 1).
2. Hebrew: swatch at the right of each row, the pair joined with the Hebrew string, the order Sextile then Trine (Task 1).
3. Legend colours equal the chord colours for every `AspectKind`, both themes (Task 1).
4. Desktop: the legend's last row is level with the readout's bottom; tablet and phone: the legend is below, not beside (Task 2).
5. The breakpoint comes from the view width, not from the box the block is placed in (Task 2).

---

### Task 1: `AspectLegend` and its tokens

**Files:**
- Create: `packages/feature_wheel/lib/src/readout/aspect_legend.dart`, `packages/feature_wheel/test/readout/aspect_legend_test.dart`
- Modify: `packages/feature_wheel/test/support/readout_harness.dart` (`pumpReadout` takes `Widget Function()? child`, defaulting to the readout; when given, the `boxWidth` wrapper still applies; its closing `setPointer` runs only if `find.byType(UnderPointerReadout)` matches, so a legend-only pump does not throw; the other parameters and the existing callers stay unchanged), `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (+ its token test), `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (and the generated localizations), `packages/feature_wheel/lib/feature_wheel.dart` (export)

**Interfaces:**
- Produces: `class AspectLegend extends StatelessWidget { const AspectLegend({super.key}); }`; tokens `ZodiannSize.aspectLegendSwatchWidth` (18), `aspectLegendSwatchStroke` (2), `aspectLegendRowGap` (6); string `aspectLegendPair(first, second)`.

- [ ] **Step 1: Write the failing tests** (`aspect_legend_test.dart`, harness in the style of `readout_harness.dart`, view size picks the breakpoint):
  - Three rows with the keys `aspect-legend-conj`, `-soft`, `-hard`, texts "Conjunction", "Sextile, Trine", "Square, Opposition"; Hebrew "צמידות", "סקסטייל, טריין", "ריבוע, אופוזיציה".
  - Each swatch is 18 × 2 and its colour equals `AspectColors.colorFor` of the row's kinds (graphite and porcelain); the two kinds of a paired row give the same colour.
  - Text style: size 12, weight 400, colour `surfaces.text2`, `softWrap: false`.
  - Threshold from both sides: phone 390 at scale 1.0 stays in three columns; 320 at scale 2.0 and bold falls back.
  - Hebrew at 390: the conjunction column is at the right, then soft, then hard.
  - Desktop (1200) and tablet (900): the rows are stacked, left edges equal, 6 px apart; phone (390): three rows share a line, equal thirds.
  - Phone at 320, scale 2.0, bold: stacked fallback, every label whole (no overflow exceptions, each text's rect inside the legend's).
  - Hebrew: each row's swatch is on the right of its text; the legend's rows end at the right edge.
  - Semantics: one label per row, swatches not in the tree.
  - Token test: the three values; `aspectLegendPair` EN / HE.
- [ ] **Step 2: Run** in `packages/feature_wheel`: `"$D/flutter" test test/readout/aspect_legend_test.dart`. Expected: FAIL (undefined `AspectLegend`).
- [ ] **Step 3: Implement** tokens, the two ARB entries with descriptions and `"placeholders": {"first": {"type": "String"}, "second": {"type": "String"}}` on `@aspectLegendPair` (the key must be used in code for the `l10n_references` guard; `l10n_key_parity_test` runs in Task 4), `flutter gen-l10n` as the package's script does, the widget (rows as a private `_LegendRow`; the phone fallback decided as D4 specifies), the barrel export.
- [ ] **Step 4: Run** the same command, then `packages/shared_ui` `"$D/flutter" test`, then `packages/feature_wheel` `"$D/flutter" test` (this includes `under_pointer_readout_test.dart`, the existing harness callers). Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-008): add the aspect legend`

### Task 2: `WheelReadoutPanel`, the placement

**Files:**
- Create: `packages/feature_wheel/lib/src/readout/wheel_readout_panel.dart`, `packages/feature_wheel/test/readout/wheel_readout_panel_test.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart`

**Interfaces:**
- Produces: `class WheelReadoutPanel extends StatelessWidget { const WheelReadoutPanel({super.key, required this.longitudes}); final Map<Body, double> longitudes; }`.

- [ ] **Step 1: Write the failing tests** (harness: the readout harness mounting the panel):
  - Harness: `pumpReadout(child: WheelReadoutPanel(...))`.
  - Phone (390): the legend's width equals the readout's width; tablet (900) in a 250 px box: the legend's left edge equals the readout's.
  - Desktop (1200 × 1000): legend right of the readout (start side in LTR, end side in RTL), 20 px gap, the legend's bottom within 1 px of the readout's bottom.
  - Tablet (900) in a 250 px box and phone (390): legend below the readout, left edges equal, 20 px (tablet) and 16 px (phone) below.
  - The breakpoint follows the view: the same 250 px box on a 1200 view still lays out beside.
  - Hebrew desktop: the legend is on the left (end side).
  - The readout still shows its chips and follows `wheelStateProvider` (no regression: reuse a pointer case from the readout tests).
- [ ] **Step 2: Run** `"$D/flutter" test test/readout/wheel_readout_panel_test.dart` in `packages/feature_wheel`. Expected: FAIL.
- [ ] **Step 3: Implement** (`Row` with `Expanded` readout and a bottom-aligned legend on desktop; `Column`, start-aligned, otherwise; gaps from `ZodiannSpace`), export.
- [ ] **Step 4: Run** the same command, then the whole package. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-008): place the legend beside or below the readout`

### Task 3: Fidelity against the design kit

**Files:**
- Create: `tool/wheel/render_aspect_legend_references.dart` (from `render_positions_table_references.dart`: Chrome DOM measurements of the kit's `.asp-legend` and `.readout` at 1200, 900 and 390 px, EN and HE; geometry does not depend on the theme, colours are checked in Task 1), `packages/feature_wheel/test/fixtures/aspect_legend/{manifest.json, README.md}`, `packages/feature_wheel/test/readout/aspect_legend_fidelity_test.dart`

- [ ] **Step 1: Write the failing test.** It loads the fixture (kit file SHA-256 in the manifest, as the other fixtures do) and compares, with real fonts loaded: each row's swatch rect and text rect, the row gap, the legend's size, and the legend's position against the readout, with a tolerance set from the measured differences.
- [ ] **Step 2: Run** `"$D/flutter" test test/readout/aspect_legend_fidelity_test.dart`. Expected: FAIL (fixtures missing).
- [ ] **Step 3: Generate the fixtures** with `"$D/dart" run tool/wheel/render_aspect_legend_references.dart` (needs local Chrome, as the existing tools do). Record the measured differences in the README and set the tolerance to the worst value × 1.5 rounded up to 0.5 px.
- [ ] **Step 4: Run** the test. Expected: PASS. Mutant check: a 1 px change of the swatch width, the row gap, or the beside/below choice must fail it.
- [ ] **Step 5: Commit** `test(ZOD-WHL-008): check the legend against the kit's layout`

### Task 4: Documentation and verification

- [ ] Run, one package at a time: `flutter test`, `flutter analyze` and `dart format --set-exit-if-changed .` in `shared_ui` and `feature_wheel`, and `dart format --set-exit-if-changed tool/wheel`; `dart test test/architecture` at the root. Record counts and the commit they cover.
- [ ] Tick the task file's criteria with the evidence level (host tests and reference measurements; **not on a device**), set Status, update `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, Completed, Next Recommended, Verification, Git State, plan path).
- [ ] Write the hand-off in `ZOD-WHL-025`'s task file: place `WheelReadoutPanel` (it holds the readout and the legend; padding, rule, 250 px column and the device check stay with 025). Note in `ZOD-WHL-024`'s file that its dependency on 008 is met once this merges.
- [ ] Independent whole-branch review (fresh reviewer), fix important findings test-first, push, open the PR, record its link.

## Risks and open items

- **Placement seam (D5):** the block goes slightly beyond "build the legend"; the owner decided on 2026-12-06 that this task owns it.
- The phone fallback to a column (D4) is not in the kit, which clips instead. It only happens at large text scale.
- Fidelity needs local Chrome, as the earlier wheel tasks did.
- No subagents: the tasks share files and a decision; sequential, native execution.

## Plan review

**Round 1 (2026-12-06), verdict: approve after corrections.** No Critical finding.
- **I1** (no harness in any Files list): applied, `readout_harness.dart` added to Task 1 with a `child` parameter.
- **I2** (phone fallback measurement ignored swatch, gap, bold, scaler, direction, unbounded width): applied in D4 and Task 1, with a two-sided threshold test.
- **I3** (phone width versus start alignment): applied in D5 and Task 2, with width and edge tests.
- **M1** weight 400, **M2** ARB placeholders, **M3** `excludeSemantics`, **M4** Hebrew phone order test, **M5** format commands, **M6** fidelity cut to geometry at EN/HE, **M7** screen paths and tablet screens: all applied.
- **D5 (needs user decision): resolved by the owner on 2026-12-06: this task owns `WheelReadoutPanel`.**

**Round 2 (2026-12-06), focused on the revision `26ca524..1e5c8e9`, verdict: approve after corrections.** Round 1 findings I1 to I3 and M1 to M7 confirmed resolved; D5 wording consistent.
- **I4** (the harness's closing `setPointer` looks up `UnderPointerReadout`, which a legend-only pump does not contain, so every Task 1 test would fail in the harness): applied, the harness runs `setPointer` only when the readout is present; existing callers must still pass (Task 1 Step 4).
- **M8** (phone legend width comes from the Column's cross-axis stretch): applied in D5.
- Open items: none.

## Implementation rulings

- **D4 phone columns:** the plan said three equal thirds. The kit's `1fr` columns have a content minimum, so they are equal only when every label fits its third; otherwise a wide column keeps its content width (the Chrome measurement at 390: 90.4, 95.6 and 128.7 px in English, equal 104 px in Hebrew). `AspectLegend` follows that (`_frWidths`) and stacks when the labels' least widths do not fit at all. Cost if wrong: none visible at 390 and wider.
- **Token name:** `ZodiannSize.aspectLegendGap` (rows and phone columns share the kit's 6 px), not `aspectLegendRowGap`.
- **Fidelity tolerance:** 2.0 px (worst measured 1.17: Flutter's 17 px rows against the kit's 17.4); the kit's tablet legend is not compared in width because the kit overflows its column there.
