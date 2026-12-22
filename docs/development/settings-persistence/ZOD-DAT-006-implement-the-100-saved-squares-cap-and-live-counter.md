# ZOD-DAT-006 - Implement the 100-saved-squares cap and live counter

## Metadata

- **ID:** ZOD-DAT-006
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 3
- **Priority:** Low
- **Status:** Completed (host; criterion 2 closed by ZOD-DAT-008, checked on an Android phone)
- **Scope:** MVP

## Description

Keep the "N of 100 saved" counter accurate and enforce the cap at the storage layer, not just in the save-flow UI.

## Implementation Details

- Counter updates live on save/delete.
- Cap is enforced in the storage layer ([ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md)) so no code path can bypass it.

## Design Reference

`design-reference/zodiann/screens/03-saved-squares_desktop_en_dark.png` ("7 of 100 saved" counter).

## Acceptance Criteria

- [x] Counter always reflects the true stored count.
- [x] No code path (including import, ZOD-DAT-008) can push the stored count above 100 without a clear message. _Open by the owner's decision (2026-12-22): the storage layer refuses and the save flow shows the message; tick it when ZOD-DAT-008 verifies the import shows its own clear message._

## Dependencies

- [ZOD-DAT-002](../settings-persistence/ZOD-DAT-002-implement-save-current-square-flow.md) — Implement "Save current square" flow
- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1

## Specification References

- DATA-2

## Notes

- **Result (2026-12-22, host only; plan `docs/plans/ZOD-DAT-006-cap-and-live-counter.md`, owner-approved with three decisions):** `SquareStore.save` now refuses a new id at 100 inside one transaction (`SavedSquaresFullException`, not a `StorageException`, never sent to the storage banner); replacing an existing id always works. `SquareStore.count()` counts every stored row, **a damaged row included** (owner decision: it takes a slot, so "100 of 100" can show over 99 listed rows). `maxSavedSquares` (100) lives in `shared_storage`; the app's `savedSquaresCap` is an alias. The counter reads `savedSquaresCountProvider` (autoDispose, watches the list, hidden while unknown or on error). The save flow checks `count()` before the dialog and shows the same cap message if the store refuses after it; a rename refused at the cap (the row was deleted meanwhile) returns `false` quietly. **Criterion 1 ticked** (storage count tests incl. a damaged row, provider and screen tests). **Criterion 2 stays open by the owner's decision:** the storage layer prevents going above 100 (tests, including two concurrent saves at 99 on the in-memory and the file-backed background-isolate database), and the save flow shows the message, but the import does not exist yet; tick it when ZOD-DAT-008 verifies its own clear message. **Phone: host only by the owner's decision**; nothing was installed on a device.
- **For ZOD-DAT-008:** import through `SquareStore.save`; it will throw `SavedSquaresFullException` for the square that would pass 100. Pre-check with `count()` (the damaged rows count) to give one clear all-or-nothing message instead of a half import, and decide whether to add a batch method with its own atomicity.
- **From ZOD-DAT-002 (2026-12-22; done by this task, see the Result):** the save flow checked the cap itself (`list().length >= savedSquaresCap`, before the dialog and again before the write), so a save is blocked with a message. `SquareStore.list()` skips unreadable rows, so the count can read low. Move the cap into the storage layer (`SquareStore.save` and the import in ZOD-DAT-008) and add a true count; then the flow can rely on it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
