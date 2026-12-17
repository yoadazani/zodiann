# ZOD-NFR-009: WCAG AA Text Contrast Audit (NFR-X5) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove, with one automated audit, that every text-on-background token pair the app actually uses meets WCAG AA in both themes, and fix the pairs that do not.

**Architecture:** One audit test in `shared_ui` holds an explicit manifest of used pairs (text at 4.5:1, non-text marks and glyph colours at 3:1), built from a systematic grep of the source, and checks both themes. Failures are fixed at the narrowest point (a label colour, a tag ink, or a token value), with MASTER.md updated to match.

**Tech Stack:** Flutter 3.50.0 (FVM), `flutter_test`.

**Spec:** `docs/development/performance-accessibility-reliability/ZOD-NFR-009-audit-wcag-aa-text-contrast-in-both-themes-nfr-x5.md`; `assets/zodiann-specification.md` NFR-X5; `design-reference/zodiann/MASTER.md` §2.1, §14.

## Global Constraints

- Branch `task/ZOD-NFR-009-wcag-text-contrast-audit`, from `main` @ `cb31d3b`. Never commit to `main`.
- Sequential, in this session. No subagent implementation.
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter` (the launcher swallows exit codes). Below, `flutter` means that binary and `dart` means `/c/Users/user/fvm/versions/3.50.0/bin/dart`, each run in the package directory named.
- Colour literals live only in `packages/shared_ui/lib/src/theme/tokens/` (ARCH-7).
- Acceptance criteria are not changed. Text is 4.5:1 (WCAG 1.4.3; all app text is under 18 px or not bold-large); non-text marks and glyph graphics are 3:1 (WCAG 1.4.11). Disabled controls are exempt (WCAG 1.4.3 exempts inactive components) and the test says so.

## Decisions (owner, 2026-12-16)

- **D1:** the solid danger button label is the near-black `onAccent` value in the dark theme (5.86:1) and white in the light theme. This supersedes ZOD-UI-004 decision D2.
- **D2:** the audit decides per pair. Only pairs actually used must pass; fix the narrowest thing; update MASTER.md to match any token change.
- **D3:** a pair no widget uses as text is listed as "not used for text" (with the grep that shows it) and is not asserted at 4.5:1. Light `ok` is one: no widget in `packages/*/lib` reads it.
- **D4:** light `danger` is darkened (one token change) so that light danger text passes 4.5:1 on every surface that carries it AND white on `danger` passes 4.5:1 at rest, hover (×1.12) and pressed (×0.94).
- **D5:** zodiac, body and aspect glyph colours are non-text graphics held to 3:1 on `bg`. Light `conj` (2.95) is nudged just darker to reach 3:1; others already pass and stay unchanged.
- **D6:** the light `center` and `today` tags (3.19 and 3.30) get a neutral text-family ink with the coloured border carrying the hue; no token change for them. Light `axis` degree text is measured on its real backdrop first and changed only if it still fails there.

## Review Focus

- A used pair missing from the manifest passes unnoticed: the manifest comes from the grep in Task 1 Step 1 and the test header names it.
- Alpha-blended colours (`accentSoft`, `dangerSoft`, `plannedOpacity`) are not opaque: the audit composites them over the backdrop the widget really sits on, with `channel = round(fg·a + bg·(1−a))`, and names that backdrop in `reason:`.
- Hover and pressed brightness filters change a label's contrast: the primary and solid-danger labels are checked at rest, hover and pressed.
- Changing light `danger` also moves the Mars marker, aspect `hard`, borders and the banner: Task 2 pins and reruns every consumer.
- The fix "in the wrong theme": a test pins dark solid-danger label = `onAccent`, light = white.

---

### Task 1: The audit manifest and test

**Files:**
- Create: `packages/shared_ui/test/theme/wcag_text_contrast_test.dart`
- Modify: `packages/shared_ui/test/theme/contrast_test.dart` (the new audit supersedes it: delete the file and its two tests, which the new file contains; one source of truth).

**Interfaces:**
- Consumes: `graphiteTokens`, `porcelainTokens` (`ZodiannTokens`: `.surfaces`, `.square`, `.zodiac`, `.bodies`, `.aspects`), `ZodiannStates.hoverBrightness` / `pressedBrightness`, `ZodiannButtonColors.resolve(ZodiannSurfaces, ZodiannButtonVariant)`.
- Produces: a `_Pair(String fg, String bg, double min, String usedBy)` manifest and `double contrast(Color fg, Color bg)` that first composites a translucent colour over its named backdrop.

- [ ] **Step 1: Build the manifest from a grep.** Run `rg -n "\.(text|text2|text3|danger|ok|accentStrong|onAccent|onDangerSolid|cellInk|axisInk|diagInk|eighthInk|axis|diag|center|today)\b" packages/*/lib apps/*/lib` and `rg -n "bodies\.|zodiac\.|aspects\." packages/*/lib`. For each hit record foreground, backdrop (including `accentSoft`/`dangerSoft` composited over the real surface) and the file. Rows to include at least: `text/text-2/text-3` on `bg`, `bg-raised`, `surface`; `text-2/text-3` on `surface-2`/`surface-3` and on `accentSoft` over the surface they sit on, only where the grep shows a use; `accentStrong` on `accentSoft`/`surface3`; `onAccent` on `accent`; `danger` text on every surface that carries it, and on `dangerSoft`; tag inks (`zodiann_tag_style.dart`); `axis` degree text (`square_axis_frame.dart:96`, `square_cell_details_text.dart:133-134`) incl. `diag`; the three `-ink` on `-fill`; `cellInk` on `cellFill`; solid-danger label on `danger` at rest, hover, pressed (hover ×1.12 and pressed ×0.94 apply the brightness matrix with clamping to both the fill and the label before measuring, as `zodiann_pressable.dart` does); highlight marks at 3 (same values as `square_highlight_contrast_test.dart`); zodiac, body and aspect colours on `bg` at 3. Unused pairs (light `ok`) are listed in a "not used for text" comment with the grep.
- [ ] **Step 2: Write the failing test** from the manifest, per theme, each `expect` with `reason: '<theme> <fg> on <bg> (<usedBy>)'`. Include `dark dangerSolid label == onAccent` and `light dangerSolid label == white` pins (test names `dangerSolid label is onAccent in dark` and `... is white in light`).
- [ ] **Step 3: Run and confirm it fails.** `flutter test test/theme/wcag_text_contrast_test.dart` in `packages/shared_ui`. Expected failures, from the review's measurements, and no others without triage: dark white on `danger` (3.37) and, only if the grep shows them used, dark `text-3` pairs on `surface-2`/`surface-3`/`accentSoft`; light white on `danger` at hover (3.72); light `danger` text on `bg`/`bg-raised` where used; light `center` and `today` tag ink (3.19, 3.30); light `axis` text if drawn on `bg` (4.45); light `conj` glyph (2.95). Record the final list in the plan's execution notes.
- [ ] **Step 4: Commit** `test(ZOD-NFR-009): add the WCAG AA text-contrast audit`.

### Task 2: Fix the failing pairs

**Files:**
- Modify: `packages/shared_ui/lib/src/theme/zodiann_surfaces.dart` (new field `onDangerSolid`, in constructor, `copyWith`, `lerp`, `==`/`hashCode`), `tokens/graphite_tokens.dart` (`0xFF0A0A0B`), `tokens/porcelain_tokens.dart` (`0xFFFFFFFF`, plus the darkened `danger` and `conj`), `packages/shared_ui/lib/src/widgets/zodiann_button_colors.dart:82` (read `s.onDangerSolid`), `zodiann_states.dart` (remove the `onDangerSolid` constant), `packages/shared_ui/lib/src/widgets/zodiann_tag_style.dart:86-93` (center and today ink).
- Modify tests that construct or pin these: `test/theme/samples.dart` and every `ZodiannSurfaces(` constructor call (`rg -n "ZodiannSurfaces\("` packages apps), `test/widgets/button_colors_test.dart` (line 41 and the pinned-shortfall test near 97–115 become passes), `test/theme/master_values_test.dart`, and the fidelity tests that pin `#DC3545` or `conj` (`rg -n -i "DC3545|dc3545|D97706"` packages apps, including `reference_swatches_test.dart`, `aspect_color_mapping_test.dart`, and the feature_wheel body-marker tests).
- Modify: `design-reference/zodiann/MASTER.md` §2.1 (`danger` and `conj` light values), §10 (solid danger label, tag ink).

**Interfaces:**
- Produces: `ZodiannSurfaces.onDangerSolid: Color` (the label on a solid `danger` fill, per theme).

- [ ] **Step 1 (D1):** add the token and wire the button; drop the states constant; update the tests above. `onDangerSolid` is not added to the `tokens` map (it is not a MASTER token); add it to `copyWith`/`lerp`/`==` tests in `theme_extensions_test.dart` and to `samples.dart` (`sampleSurfaces`, `copyAllZodiannSurfaces`). Run `flutter test test/widgets/button_colors_test.dart`.
- [ ] **Step 2 (D4):** find the new light `danger` with a scratch script in the scratchpad that darkens `0xFFDC3545` in steps until: (a) 4.5 on every light surface carrying danger text in the manifest, (b) white on it ≥ 4.5 at hover ×1.12, (c) Mars marker and aspect `hard` on `bg` still ≥ 3. State the value and the measurements in the test reason, update `master_values_test.dart`, the fidelity tests and MASTER (§2.1 states the deviation from kit.css `danger`; `reference_swatches_test.dart` records it as owner-decided). Keep `dangerSoft` at the kit value `(220,53,69,.08)`: `danger_soft_test.dart` pins it to kit.css and a 0.08 tint is visually unchanged; the manifest row for danger text on `dangerSoft` is computed against that value. Search with `rg -n "220, ?53, ?69|DC3545" -i packages apps design-reference` so the RGB form is found too. Show the value to the owner in the final report; it is a visible colour change.
- [ ] **Step 3 (D5):** darken light `conj` to the nearest value ≥ 3:1 on `bg`, checking that it stays distinct from `hard` and `soft`. Light `conj` equals light `center` today (`0xFFD97706`); after the nudge they differ, so update any test pinning that equality (check `aspect_color_mapping_test.dart`), its pins and MASTER.
- [ ] **Step 4 (D6):** the tag style in `zodiann_tag_style.dart` is shared by both themes, so change only the theme that fails: if the audit shows dark `center`/`today` ink passing 4.5, make the ink theme-conditional (a new `SquareColors` field `tagInkCenter`/`tagInkToday`, or an ink chosen from brightness) so only light uses the neutral text-family ink (`surfaces.text2`, as the plain tag does), with the coloured border unchanged in both. If dark also fails, use neutral ink in both and flag the dark change to the owner. State the choice in the commit message. Measure light `axis` text on its real backdrop and change a value only if it still fails. Update `tag_test.dart` and `tag_sheet_test.dart`.
- [ ] **Step 5:** `flutter test` in `packages/shared_ui`; expect the audit and all suites to pass.
- [ ] **Step 6: Commit** `fix(ZOD-NFR-009): meet AA for the used text pairs` (one commit per decision step is fine).

### Task 3: Regression sweep and records

- [ ] **Step 1:** run `flutter test` one package at a time in `packages/shared_ui`, `packages/feature_wheel`, `packages/feature_square`, and each other package or app `rg` showed reading the changed tokens (`apps/astro_mobile` at least); then `flutter analyze` and `dart format --set-exit-if-changed .` in each package changed. Expected: exit 0, counts recorded.
- [ ] **Step 2:** after verification, update `docs/PROGRESS.md` (result, decisions D1 to D6, verification with the commit it covers, Git State) and `docs/development/TASKS.md` and the task file Status to Done.
- [ ] **Step 3: Commit** `docs(ZOD-NFR-009): record the NFR-X5 audit`.

## Risks

- A darker light `danger` ripples to Mars, aspect `hard`, borders and the banner; Task 2 Step 2 constrains and tests those.
- A visible palette change (light `danger`, `conj`, tag ink) is flagged to the owner; a phone check is offered, not assumed.

## Plan review

**Round 1 (verdict: needs user decision).** C1 applied (token on `ZodiannSurfaces`, files named). C2 applied (grep-built manifest, added rows). C3 applied (light hover failure added; fixed by D4). I1 applied (compositing rule). I2 applied (search procedure, pinned tests named). I3 applied (grep-driven sweep). I4 applied (old test file superseded). I5 applied (pin tests). I6 applied (exact commands). M2/M3 applied. Needs-user-decision items resolved by the owner as D4, D5, D6.

**Round 2 (verdict: approve after corrections).** I1 applied (D6 changes only the failing theme; theme-conditional ink). I2 applied (`dangerSoft` kept at the kit value; RGB-form search; kit deviation recorded). M1 to M4 applied (`tokens` map, clamped brightness on both colours, `conj`/`center` equality, wording). No open items.

## Execution notes

- Review of the implementation changed two decisions with the owner (2026-12-17): light `conj` and `soft` are darkened for the chords on the inner disc (3:1 at 90 % on `bg-raised`), and the crossing-results time uses text-2 on hovered rows. Light `axis` stays at its kit value: the compass frame sits on the panel `surface`, where it passes (4.81:1), so D6's axis condition did not trigger.
- Light `sun` on the inner disc (2.87:1) was fixed before merge: `#B98500` to `#B38100` (3.04:1), with the glyph test extended to `bg-raised` and `surface`.
- Known limitation, accepted by the owner: the outline danger button's light label at hover (4.19:1 on `bg`); the variant has no production use.
