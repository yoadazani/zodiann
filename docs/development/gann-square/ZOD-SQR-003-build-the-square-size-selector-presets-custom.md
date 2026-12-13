# ZOD-SQR-003 - Build the square-size selector (presets + custom)

## Metadata

- **ID:** ZOD-SQR-003
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Build the size control: four presets plus a custom cell-count entry, with the actual rounded-up cell count displayed.

## Implementation Details

- Presets: 9×9, 13×13, 17×17, 21×21, Custom (segmented control).
- Custom: numeric entry for cell count, 9–3,721, rounded up to the next odd-sided full square (max 61×61); the "Cells" field is disabled unless Custom is selected.
- Below a rule, display the actual count and dimensions, e.g., "289 cells, 17 × 17" (SQ-10's display requirement).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` "Size" segmented control + "Cells" field + the "289 cells, 17 × 17" line below the rule.

## Acceptance Criteria

- [x] Selecting a preset sets the exact size; Custom unlocks the Cells field.
- [x] Entering 290 in Custom rounds up to the next odd-sided square (19×19 = 361) and displays "361 cells, 19 × 19".
- [x] Entering a value above 3,721 is clamped/rejected with a clear message (NFR-R2), capping at 61×61.

## Dependencies

- [ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md) — Implement the input/field component
- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-GAN-001](../computation-engine/ZOD-GAN-001-implement-the-gann-spiral-position-formulas-k-j-i.md) — Implement the Gann spiral position formulas (k, j, i, θ)

## Specification References

- SQ-10
- NFR-R2

## Notes

- Built (host-verified; nothing mounts the control until ZOD-SQR-020): in `feature_square`, `SquareState.customSize` (the user chose Custom; the control also shows Custom for any non-preset side, so a loaded square needs no flag and only the side is saved), `SquareController.selectPresetSize`, `selectCustomSize` and `setCustomCells`, the pure `squareSideForCells`, `parseSquareCells` and `squareSizeIsCustom` (`square_derived.dart`), `SquareSizeField` (Size control + Cells field) and `SquareCellsSummary` (the "289 cells, 17 × 17" line).
- Rules: a typed count is applied on Enter or when the field is left, never per keystroke; a valid count is rounded up to the next odd side and the field then shows the rounded count; a value above 3,721 (or below 9, empty, signed, decimal, grouped, non-numeric) is rejected with a message under the field, the last valid size is kept, so the square never exceeds 61 × 61. The Cells field shows plain digits (`3721`), where the kit prints `3,721`; the summary line keeps the grouping.
- The rule above the summary line, the Today tag and today's cell number (not the selected cell; MASTER §8.1), and how the Size and Cells fields wrap on a phone, belong to ZOD-SQR-019 and ZOD-SQR-020. The error message is not in the kit (EN and HE written here).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
