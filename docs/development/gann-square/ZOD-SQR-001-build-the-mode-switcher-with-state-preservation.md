# ZOD-SQR-001 - Build the mode switcher with state preservation

## Metadata

- **ID:** ZOD-SQR-001
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Build the Numbers/Dates/Date-and-time segmented control, preserving size and the selected cell across a mode switch when the cell is still valid.

## Implementation Details

- Uses [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) segmented control.
- Switching mode must keep the current size and selected-cell index; if the previously selected cell no longer exists at the current size, clear the selection rather than erroring.
- Mode switch also toggles visibility of mode-specific controls (anchor field type, "Show up to today" availability) wired in [ZOD-SQR-002](../gann-square/ZOD-SQR-002-build-the-anchor-field-and-anchor-to-today-now-shortcut.md)/004.

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` "Mode" control (Numbers / Dates selected / Date and time).

## Acceptance Criteria

- [x] T-UI-3 passes (mode-switch portion): switching mode preserves size and selected cell when still valid. *(Host: all six mode pairs on the state, and taps through the field, keep size 21 and cell 300; `feature_square/test/state/square_state_test.dart`, `test/square_mode_field_test.dart`. The behaviour is spec SQ-1; T-UI-3 itself is about the anchor and cell count.)*
- [x] Switching from a larger to a smaller size and back does not crash if the previous selection is out of range. *(Host: `setSize` 21, 9, 21 with cell 300 clears the selection, does not restore it, and the field keeps working; the 81/82 boundary at size 9.)*
- [x] ARCH-3 (handed over from ZOD-FND-005): this screen's state is kept in exactly one Riverpod provider, and its derived values are pure functions of that state, verified by a test. The screen adds no nested `ProviderScope`; it uses the app's root scope. *(Host: `test/architecture/square_single_provider_test.dart` scans `feature_square/lib` for one provider, no scope and no riverpod in `square_derived.dart`; `test/square_arch3_test.dart` checks what the field reads.)*

## Dependencies

- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) — Implement Gann date/number mapping per mode

## Specification References

- SQ-1
- T-UI-3
- ARCH-3

## Notes

Plan: [`docs/plans/ZOD-SQR-001-mode-switcher.md`](../../plans/ZOD-SQR-001-mode-switcher.md). Verified on the host only: nothing mounts the field until ZOD-SQR-020. The first criterion cites T-UI-3; the mode-switch rule is spec SQ-1 (T-UI-3 covers the anchor and cell count). The initial state (Dates, 17 x 17) is not specified anywhere; ZOD-SET-004 later seeds it.

Handed over from ZOD-FND-005 criterion 3. ARCH-3 requires one Provider per screen, not one ProviderScope per screen. This task owns verifying it for its screen.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
