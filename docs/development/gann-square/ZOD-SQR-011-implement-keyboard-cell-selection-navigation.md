# ZOD-SQR-011 - Implement keyboard cell-selection navigation

## Metadata

- **ID:** ZOD-SQR-011
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Not Started
- **Scope:** MVP

## Description

With an external keyboard, arrow keys move the selected cell one step in each board direction, stopping at the edge. With a screen reader, the user can move between the square's cells and select one.

## Implementation Details

- Up/Down/Left/Right move the selection by one cell on the physical board grid (not by spiral order), clamped at the square's edge.
- Must work on the square, which is always LTR-rendered ([ZOD-SQR-016](../gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md)) regardless of app language — confirm arrow-key directions map to the same physical cells in both RTL and LTR app modes (since the square itself never flips).
- Give each cell of the canvas its own screen-reader semantics (a label and a select action), so a screen reader can move between cells (NFR-X2). A 61 × 61 square has 3,721 cells, so check the cost.

## Design Reference

No direct design reference applies — behavioral/accessibility interaction on the already-designed grid.

## Acceptance Criteria

- [ ] Each arrow key moves selection exactly one cell in the corresponding board direction.
- [ ] Selection cannot move past the square's edge.
- [ ] Arrow-key mapping is identical in Hebrew and English builds (square never mirrors).
- [ ] With TalkBack, the user can move between cells, hear which cell is focused and select it. *(The VoiceOver half is in [ZOD-IOS-011](../ios/tasks/ZOD-IOS-011-audit-voiceover-and-verify-ios-device-behavior.md).)*

## Dependencies

- [ZOD-SQR-010](../gann-square/ZOD-SQR-010-implement-cell-tap-to-select-and-details-panel-wiring.md) — Implement cell tap-to-select and details-panel wiring

## Specification References

- SQ-19
- NFR-X2

## Notes

- **From ZOD-SQR-010 (2026-12-11):** move the selection with `SquareController.select`; `SquareBoard` is the place for the focus and key handling. The tap detector in `SquareCanvas` is excluded from semantics, so per-cell semantics need their own tap action.
- **From ZOD-SQR-020 (2026-12-13):** there is no empty selection. Arrow keys and each cell's "selected" semantics start from the shown cell (`squareShownCell`), not from `SquareState.pickedCell`, which is null until a tap; `select` takes a non-null cell.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
