# ZOD-XLS-009 - Meet the export performance budget (≤3s at 61×61, non-blocking)

## Metadata

- **ID:** ZOD-XLS-009
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** In Progress (criterion 1 passed on the phone; criterion 2 not demonstrated, owner decision open)
- **Scope:** MVP

## Description

Ensure generating the maximum-size export completes within the spec's time budget without freezing the interface.

## Implementation Details

- Run the XML-generation/ZIP-packing work off the UI thread (isolate, consistent with ARCH-1's general rule for heavy computation).
- Profile the full pipeline (Helper sheet + Square + Cell list + Details + ZIP packaging) at 61×61/3,721 cells.

## Design Reference

No direct design reference applies to the computation; the resulting UI (disabled button, progress toast) is [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md).

## Acceptance Criteria

- [x] EX-5 passes: 61×61 export completes within 3 seconds on a mid-range device.
- [ ] The UI thread remains responsive (no dropped frames) during the export.

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md) — Implement the "Cell list" sheet
- [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) — Implement the "Details" sheet
- [ZOD-XLS-007](../excel-export/ZOD-XLS-007-implement-cached-values-recalculate-on-open-flag.md) — Implement cached values + recalculate-on-open flag

## Specification References

- EX-5

## Notes

Criterion 1: passed on the Galaxy A51 (profile build); the slowest of 54 runs was 1,010 ms. Criterion 2: **not demonstrated**. Against the originally approved gate (plan D5) it was not demonstrated and not met as measured (9 of 24 pairs); the owner's later amendment (the UI thread inside the NFR-002 rule, the raster thread and gaps no worse than idle) passed for the UI thread and was not demonstrated for the raster thread and gaps (raster p99 over 16 ms in 14 of 24 export windows against 11 of 24 idle, higher with the export in 15 of 24 pairs; 6 of 24 export windows over the 33.4 ms cap; only the last 6 pairs used the corrected window start). It is not an accepted exception. See `docs/spikes/ZOD-XLS-009-export-performance.md` and the evidence in `docs/spikes/ZOD-XLS-009-evidence/`. Proposed next step: a test that isolates export-related frame impact from idle variability, planned and independently reviewed in `docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md` (not implemented; it needs the owner's decisions D-A to D-F in that plan before any device run).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
