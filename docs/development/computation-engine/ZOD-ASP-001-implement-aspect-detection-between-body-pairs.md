# ZOD-ASP-001 - Implement aspect detection between body pairs

## Metadata

- **ID:** ZOD-ASP-001
- **Category:** [Computation Engine](../README.md#computation-engine) (`computation-engine/`)
- **Phase:** Phase 1
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Implement the pairwise aspect check used by the wheel's chord lines and the (optional-extension) active-aspect list.

## Implementation Details

- For every pair of bodies excluding the node (node never takes part in aspects), compute `Δ = |wrap180(l₁ − l₂)|`.
- Check the five aspect rows in table order (conjunction, sextile, square, trine, opposition); an aspect exists when `|Δ − angle| ≤ orb`; the **first match in table order decides** (do not report multiple aspects for one pair).
- Orb values are configurable (default table below), read from `UserSettings` (wired once [ZOD-SET-006](../settings-persistence/ZOD-SET-006-build-the-wheel-and-computation-panel.md) exists; until then, default to the fixed table).
- Color mapping: conjunction → amber; sextile, trine → turquoise; square, opposition → red (exact tokens resolved in [ZOD-UI-001](../shared-ui-design-system/ZOD-UI-001-implement-the-color-token-values-dark-light.md)'s `AspectColors`).

| Aspect | Angle | Default orb (±) |
|---|---|---|
| Conjunction | 0° | 8° |
| Sextile | 60° | 4° |
| Square | 90° | 6° |
| Trine | 120° | 6° |
| Opposition | 180° | 8° |

## Design Reference

No direct design reference applies to the detection logic; the resulting chord-line rendering is specified in `design-reference/zodiann/MASTER.md` §7.2 and built in [ZOD-WHL-007](../zodiac-wheel/ZOD-WHL-007-render-aspect-chords-on-the-inner-disc.md).

## Acceptance Criteria

- [x] T-ASP-1 passes: every aspect-angle/orb boundary in the table is tested exactly at the orb and just outside it. (Verified by [ZOD-TST-009](../testing-qa/ZOD-TST-009-author-the-aspect-boundary-value-test-suite-t-asp-1.md), the dedicated suite: `packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart`, 21 passed at `72af84a`.)
- [x] The node never appears in any detected aspect pair. (`find_aspects_test.dart`; `Aspect` refuses the node.)
- [x] Exactly one aspect (or none) is ever reported per pair, per the "first match wins" rule. (`find_aspects_test.dart`, with orbs wide enough for two rows to match.)

## Dependencies

- [ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md) — Implement retrograde detection and position formatting
- [ZOD-FND-012](../foundations-architecture/ZOD-FND-012-define-usersettings-squareconfig-highlightrule-crossing-dart-data.md) — Define `UserSettings`, `SquareConfig`, `HighlightRule`, `Crossing` Dart data classes

## Specification References

- "Aspects" table and rule
- WH-6
- T-ASP-1

## Notes

- **From ZOD-L10-007 (2026-11-14):** `AspectKind` already exists in `astro_core` (`conjunction, sextile, square, trine, opposition`, the table order). Add the angle and orb here, and keep the order and the JSON keys (pinned by `astro_core/test/entity_keys_test.dart`). Names come from `ZodiannLocalizations.aspectName` (`shared_ui`).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Computation Engine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
