# ZOD-XLS-009 - Meet the export performance budget (≤3s at 61×61, non-blocking)

## Metadata

- **ID:** ZOD-XLS-009
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (criterion 1 passed on the phone; criterion 2 closed by an owner-approved exception, not passed and not proven; see Notes)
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
- [ ] The UI thread remains responsive (no dropped frames) during the export. *Not ticked: closed by an owner-approved exception, not passed and not experimentally proven (see Notes).*

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md) — Implement the "Cell list" sheet
- [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) — Implement the "Details" sheet
- [ZOD-XLS-007](../excel-export/ZOD-XLS-007-implement-cached-values-recalculate-on-open-flag.md) — Implement cached values + recalculate-on-open flag

## Specification References

- EX-5

## Notes

Criterion 1: passed on the Galaxy A51 (profile build); the slowest of 54 runs was 1,010 ms. Criterion 2: **not demonstrated**. Against the originally approved gate (plan D5) it was not demonstrated and not met as measured (9 of 24 pairs); the owner's later amendment (the UI thread inside the NFR-002 rule, the raster thread and gaps no worse than idle) passed for the UI thread and was not demonstrated for the raster thread and gaps (raster p99 over 16 ms in 14 of 24 export windows against 11 of 24 idle, higher with the export in 15 of 24 pairs; 6 of 24 export windows over the 33.4 ms cap; only the last 6 pairs used the corrected window start). The measurements did not demonstrate it; it is closed by an owner-approved exception (2026-12-28), not by a pass. See `docs/spikes/ZOD-XLS-009-export-performance.md` and the evidence in `docs/spikes/ZOD-XLS-009-evidence/`. PR #186 is merged into `main` (merge commit `3af35ef7`); the merge did not close criterion 2. **Criterion 2 is closed by an owner-approved exception (2026-12-28):** no confirmed performance problem was demonstrated, the measurements are inconclusive and do not establish user-visible degradation, so no further frame-isolation testing or optimisation is done and the remaining uncertainty is accepted (see `docs/spikes/ZOD-XLS-009-export-performance.md`, "Closure of criterion 2"). The frame-isolation study (a test that isolates export-related frame impact from idle variability) was left open and is not pursued: planned and independently reviewed in `docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md`, with only the pilot recorder built. Pilot 1 (test-only recorder, one launch, 57 windows) lost 11.1% of its `FrameTiming` records to Android's 1,023-character log-line limit and read its closing totals after printing, so its frame figures are unreliable and unused. The recorder was then fixed (at most 25 records and 900 characters per line, each with chunk, count and checksum; totals taken before printing) and the test plan corrected to three orders and a new rule V6 (unreported frames). Pilot 2 captured every record intact and reconciled (12,228 frame records, 12,229 clock records, 57 windows, clock and frame time aligned within 1 ms), but two of its technical checks failed: one window had no earlier frame callback (a `FrameTiming` record existed), and two idle windows ran 7.7 and 7.8 ms over the nominal 2 s (the 5 ms limit is a technical tolerance, not a plan requirement). 51 of 12,279 frames (0.42%) were never reported to `FrameTiming`, 8 of them in the 19 export windows and 16 in the 38 idle windows; the cause is not established (a frame dropped while the raster thread is behind is a hypothesis only), and callbacks and `FrameTiming` each lack about 47 frames the other has. No performance metric was computed, no margin was chosen, and criterion 2 is unchanged. Decisions left unresolved and kept as history (the study is not pursued): D-A to D-F of the test plan (the margin D-A first), whether the two failed checks matter, the level used for V6 (98.3%, chosen for consistency) and which data series G33 uses. Records: `docs/spikes/ZOD-XLS-009-frame-study/pilot/README.md` and `pilot2/README.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
