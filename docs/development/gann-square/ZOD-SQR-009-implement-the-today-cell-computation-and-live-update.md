# ZOD-SQR-009 - Implement the "today" cell computation and live update

## Metadata

- **ID:** ZOD-SQR-009
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Wire [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md)'s "cell of today" into the square's live state so the today border ([ZOD-SQR-008](../gann-square/ZOD-SQR-008-implement-cell-border-stacking-selected-today-center.md)) and the controls panel's "Today — Cell N" tag stay correct as real time passes or the anchor changes.

## Implementation Details

- Recompute today's cell whenever the anchor, mode, or size changes.
- Controls-panel summary row shows a "Today" tag plus the cell number (e.g., "Today — Cell 209," visible in the mockup's summary line).
- Only applies in dates and date-and-time modes (no "today" concept in numbers mode).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` summary row: "289 cells, 17 × 17 — Today — Cell 209".

## Acceptance Criteria

- [x] Today's cell number updates correctly after any anchor/mode/size change.
- [x] T-GAN-4's today-marking portion passes, including across a DST boundary.

## Dependencies

- [ZOD-SQR-003](../gann-square/ZOD-SQR-003-build-the-square-size-selector-presets-custom.md) — Build the square-size selector (presets + custom)
- [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) — Implement Gann date/number mapping per mode
- [ZOD-SQR-008](../gann-square/ZOD-SQR-008-implement-cell-border-stacking-selected-today-center.md) — Implement cell border stacking (selected, today, center)

## Specification References

- SQ-7
- T-GAN-4

## Notes

- **From ZOD-SQR-008 (2026-12-10):** the today border is drawn from `SquareCanvas.todayCell`. Pass null in numbers mode; a number beyond the square is safe and draws nothing.
- **Done (host) 2026-12-10.** Plan: [`docs/plans/ZOD-SQR-009-today-cell-live-update.md`](../../plans/ZOD-SQR-009-today-cell-live-update.md). `squareTodayCell` computes the number (also used by "Show up to today"); `SquareTodayHost` keeps it current with one minute timer and notifies only when it changes; `SquareTodaySummary` is the "Today · Cell N" tag. The number does not depend on the size, so a size change needs no recalculation. No device check is possible: nothing mounts these widgets until ZOD-SQR-019 and 020. A device time-zone change at runtime is not verified.
- **Deferred minors from the code review:** a screen reader reads the tag and "Cell N" as two stops (wrap them in `MergeSemantics`); a host mounted before any lifecycle event and then sent straight to paused or detached keeps ticking (also wire `onPause` and `onDetach`); the timer keeps running while the screen is offstage under another route; no lifecycle test goes as far as `paused`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*

- **From ZOD-UI-009 (2026-11-17):** the controls-summary Today tag is `ZodiannTag(variant: ZodiannTagVariant.today, label: <localized>)` (see SQR-019).
