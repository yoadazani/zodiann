# ZOD-ABT-004 - Build the Gann method explanation block

## Metadata

- **ID:** ZOD-ABT-004
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** Low
- **Status:** Done
- **Scope:** MVP

## Description

Build the formula-set display explaining the spiral/angle/highlight rules in plain language plus the literal formula block.

## Implementation Details

- Prose explanation ("1 sits in the center, 2 to its left, and the spiral continues clockwise...") plus the literal `k`, `j`, `i`, `θ` formula block and the Blue/Yellow/Gray swatch-labeled conditions, left-to-right regardless of app language (geometric/mathematical content, consistent with the wheel/square's never-mirror rule).

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` "Gann method" panel (exact formula block and swatch layout).

## Acceptance Criteria

- [x] Formula block matches the spec's "Gann spiral" formulas exactly.
- [x] Formula block itself stays LTR in the Hebrew build (consistent with the square never mirroring), while surrounding prose is translated and correctly directional.

## Dependencies

- [ZOD-ABT-001](../about/ZOD-ABT-001-build-the-about-screen-hero.md) — Build the About screen hero
- [ZOD-GAN-001](../computation-engine/ZOD-GAN-001-implement-the-gann-spiral-position-formulas-k-j-i.md) — Implement the Gann spiral position formulas (k, j, i, θ)
- [ZOD-GAN-002](../computation-engine/ZOD-GAN-002-implement-gann-highlight-classification-blue-yellow-gray.md) — Implement Gann highlight classification (blue/yellow/gray)

## Specification References

- "Gann spiral" formula block
- MASTER.md §9

## Notes

- **Built on the host and checked on a phone (2026-12-24; plan `docs/plans/ZOD-ABT-004-gann-method-block.md`).** `AboutGannPanel` shows the translated sentence, the literal formula block and the three conditions beside the square's own swatches, in one column after Method settings (the kit's two-column desktop grid is not built; the owner chose one column for now, to be done after ZOD-ABT-007).
- **Criterion 1 is read as the same four formulas with the same operands and operators, in the mockup's typographic notation** (⌈ ⌉, √, ÷, ², −), not the specification's ASCII `ceil`, `sqrt`, `/` (owner choice). `about_gann_panel_test.dart` pins the text; `about_gann_classification_test.dart` ties the printed conditions to the specification's meaning (axes at multiples of 90°, diagonals 45°, eighths 22.5°) over rings 1 to 12 and to `gann_core`.
- **The swatches carry the label; no colour words are printed** (owner choice, as the mockup). Each legend row has a screen-reader label made of the existing legend name and the condition ("Axes: i mod 2k = 0"); the `+` and `×` marks are not read apart.
- **Criterion 2 is met:** the formula block and the conditions are left to right and left-aligned in the Hebrew build; the sentence and the head are translated and right to left; the legend follows the language direction. The `⌈ ⌉` brackets come from Noto Sans Symbols by fallback (not in IBM Plex); they render on the host and on the phone, a little shorter than Plex's capitals.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
