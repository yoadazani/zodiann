# ZOD-UI-012 - Implement the banner component (neutral + danger)

## Metadata

- **ID:** ZOD-UI-012
- **Category:** [Shared UI & Design System](../README.md#shared-ui-design-system) (`shared-ui-design-system/`)
- **Phase:** Phase 2
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

Build the inline banner used for range/ΔT warnings and storage-unavailable messages.

## Implementation Details

- Neutral banner: `accent-soft` fill, `accent-line` border — used for SQ-6 "today out of range" messages and ΔT/date-range warnings (R-2).
- Red/danger banner: used for unavailable storage (NFR-R1).

## Design Reference

`design-reference/zodiann/MASTER.md` §10 "Feedback" (banner rows); `design-reference/zodiann/components/components_dark.png`/`_light.png`.

## Acceptance Criteria

- [x] Both banner variants match the component sheet.
- [x] Banner text is sourced from localized strings, never hard-coded (L-8).

## Dependencies

- [ZOD-UI-001](../shared-ui-design-system/ZOD-UI-001-implement-the-color-token-values-dark-light.md) — Implement the color token values (dark + light)
- [ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md) — Implement the typography scale
- [ZOD-UI-003](../shared-ui-design-system/ZOD-UI-003-implement-spacing-radius-elevation-and-sizing-tokens.md) — Implement spacing, radius, elevation, and sizing tokens

## Specification References

- SQ-6
- R-2
- NFR-R1
- MASTER.md §10 "Feedback"

## Notes

- **Grouped with ZOD-SQR-004 (2026-12-10):** built on one branch with ZOD-SQR-004, its first consumer (the two SQ-6 messages). API: `ZodiannBanner(variant: neutral/danger, icon, message)`; the caller picks the icon (`info` or `alert`). Text is `ZodiannTextStyles.small` (13 sp, `fs-sm`); both variants draw the icon in `accent-strong`, as the rendered component sheet does. A measured sheet test (`banner_sheet_test.dart`) covers both themes. Plan: `docs/plans/ZOD-UI-012-ZOD-SQR-004-banner-and-show-up-to-today.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Shared UI & Design System" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
