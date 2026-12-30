# ZOD-XLS-017 - Document the Excel export's known limits

## Metadata

- **ID:** ZOD-XLS-017
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Low
- **Status:** Done: host verified (code head `c30aebd7`); the Details limits rows were seen in Excel desktop and LibreOffice (English and Hebrew); Google Sheets Android 9x9 viewed, web NOT RUN. Record: `docs/spikes/ZOD-XLS-verification-2026-12-30-excel-export.md`
- **Scope:** MVP

## Description

Surface the three documented file limits to the user at the right moments, rather than letting them discover them as silent bugs.

## Implementation Details

- Changing size/mode requires re-exporting (no in-file way to do it) — reflect this in the Details sheet and/or export-time copy.
- The file has no time zone; a DST jump in date-and-time mode isn't modeled in the file, so it may show a different hour than the app on days when the clock jumps — document in the Details sheet.
- An anchor date before 1900 is not supported in Excel — validate at export time and show a clear message rather than producing a broken file.

## Design Reference

No direct design reference applies — this is a messaging/validation task layered on [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) and [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md)'s toast system.

## Acceptance Criteria

- [x] Attempting to export with an anchor before 1900 is rejected with a clear message before file generation starts. _(Host: controller tests with the real `SquareSheetInput.fromConfig`: 1899-12-31 in dates and date-and-time mode, a UTC-5 local date, the 1900-01-01 boundary, numbers mode; the builder is never called, no file is saved, one error toast in English and Hebrew. Not seen on a phone.)_
- [x] The Details sheet documents the no-timezone and re-export-required limits in plain language. _(Host, XML level: both rows in the English and Hebrew files, the no-time-zone row in date-and-time mode only, the disclaimer still last. No spreadsheet application has opened it.)_

## Dependencies

- [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) — Implement the "Details" sheet
- [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md) — Build the export status UI (disabled button + toast states)

## Specification References

- "Limits that will remain in the file"

## Notes

- **Cross-reference (ZOD-ABT-005, 2026-12-24).** The Details sheet also carries the fixed "Not advice" disclaimer (R-5), added to ZOD-XLS-006. It is not one of the three file limits and needs no toast; keep it apart from the limits text.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
