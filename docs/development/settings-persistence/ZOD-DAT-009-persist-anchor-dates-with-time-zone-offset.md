# ZOD-DAT-009 - Persist anchor dates with time-zone offset

## Metadata

- **ID:** ZOD-DAT-009
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Completed (host; no phone check, by the owner's decision)
- **Scope:** MVP

## Description

Store every saved anchor with its time-zone offset at save time, so a square opens with exactly the same dates even after travel or a DST change.

## Implementation Details

- `SquareConfig.anchor` stores the offset alongside the moment (per the `DateTime?` field's documented "with time zone offset" requirement in the data model). Since ZOD-FND-012 (2026-11-12), the anchor is an `OffsetDateTime` (UTC instant + offset minutes, JSON as ISO-8601 with offset), so this task persists that value and verifies the behaviour below. It does not need to change the class.
- Verify this specifically across a DST boundary and a simulated time-zone change.

## Design Reference

No direct design reference applies — data-integrity requirement.

## Acceptance Criteria

- [x] A square saved before a DST transition, reopened after it, still shows the exact same anchor date/time it was saved with.
- [x] Reopening on a device in a different time zone than where it was saved still shows the original anchor moment correctly.

## Dependencies

- [ZOD-DAT-002](../settings-persistence/ZOD-DAT-002-implement-save-current-square-flow.md) — Implement "Save current square" flow
- [ZOD-FND-012](../foundations-architecture/ZOD-FND-012-define-usersettings-squareconfig-highlightrule-crossing-dart-data.md) — Define `UserSettings`, `SquareConfig`, `HighlightRule`, `Crossing` Dart data classes

## Specification References

- DATA-4

## Notes

- 2026-11-12 (per the [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) time-zone decision): "identical / same anchor moment" means the same instant **and** offset. In date-and-time mode, the loaded cells re-display in the device's current zone after travel; dates mode is unchanged.
- **Result (2026-12-23):** verified by tests only; no production code changed (the model, JSON, mapper and open path already carried the offset). Plan: `docs/plans/ZOD-DAT-009-persist-anchor-offset.md`. Criterion 1: `apps/astro_mobile/test/saved/anchor_persistence_test.dart`, group "criterion 1" (spring and autumn change, both modes, save, restart on a real SQLite file, open: same anchor instant and offset, same field text and cell labels). Criterion 2: group "criterion 2" (UTC-5 and a DST zone; dates mode keeps the date, date-and-time keeps the instant and shows it in the new zone, with hand-derived literals). Also: the stored text, the repeated autumn hour and extreme offsets (`drift_square_store_test.dart`, `backup_file_test.dart`), an anchor without an offset is refused, and the anchor does not move on load or on leaving the field (the repeated hour and the skipped hour). Reading of the criteria (D1): the saved instant and offset never change; dates mode shows the same calendar date; date-and-time mode shows the same instant in the device's current zone, and in the same zone after a clock change it reads identically, because the offset is read at the anchor instant. Mutation check (each new test fails under at least one): mutation 1 (offset recomputed from the device zone at the anchor instant) fails the four criterion 2 tests; 1b (offset from the zone at the current clock time) fails the four criterion 1 tests, the four criterion 2 tests and the skipped-hour test; 2 (`toIso8601String` emits the UTC instant with `Z`) fails the stored-form, repeated-hour and offset store tests, the backup repeated-hour test and every app test; 3 (the parser accepts a missing offset) fails the two missing-offset tests; 4 (`_commit` re-parses unchanged text) fails the repeated-hour app test only. No phone check (owner decision).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
