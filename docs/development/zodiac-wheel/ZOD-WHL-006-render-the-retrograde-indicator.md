# ZOD-WHL-006 - Render the retrograde indicator (℞)

## Metadata

- **ID:** ZOD-WHL-006
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Medium
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Mark a backward-moving body with ℞ next to its degree label on the wheel.

## Implementation Details

- ℞ rendered in `asp-hard` color (MASTER.md §2.3), next to the degree number, only for bodies whose speed is negative ([ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md)).
- The node never gets this mark on the wheel (it has its own constant "mean" semantics, shown only in the positions table, not as ℞ on the wheel face) — WH-5 explicitly excludes it here.
- Append U+FE0E to the ℞ glyph per the typography spec ([ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md)) so it never renders as emoji.

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` (visible ℞ marks next to Jupiter, Venus, Saturn, Neptune in the sample data) for exact placement and color.

## Acceptance Criteria

- [x] ℞ appears only on bodies with negative speed.
- [x] ℞ never appears next to the node on the wheel face.
- [x] Color matches `asp-hard` token exactly.

## Dependencies

- [ZOD-WHL-004](../zodiac-wheel/ZOD-WHL-004-render-body-markers-glyph-degree-label-connector-true-position-dot.md) — Render body markers (glyph, degree label, connector, true-position dot)
- [ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md) — Implement retrograde detection and position formatting

## Specification References

- WH-5
- MASTER.md §2.3

## Notes

- **From ZOD-UI-002 (2026-11-13):** take ℞ from `ZodiannGlyphs.retrograde` (U+211E + U+FE0E) and draw it with a `ZodiannTextStyles` style (the glyph style, or a UI role — both fall back to Noto Sans, which has ℞).
- **From ZOD-EPH-005 (2026-11-30):** draw ℞ only when `motionOf` gives `BodyMotion.retrograde`, never for `meanRetrograde` (the node).

- **From ZOD-WHL-004 (2026-12-05):** add the motion to `BodyMarker` (and to its equality) and draw ℞ beside the label in `BodyMarkersLayer`.

- **Done 2026-12-07 (host).** `BodyMarker.motion` (from `motionOf`), `wheelMarkers(results, …)`, and ℞ in `asp-hard` directly after the degree in `BodyMarkersLayer`. Plan: `docs/plans/ZOD-WHL-006-retrograde-indicator.md`. The criteria are ticked on the host tests and the comparison with Chrome renderings of the kit, **not on a device**: the app does not mount the wheel screen before ZOD-WHL-025.
- **Correction to Design Reference (2026-12-07):** the sample data and the screenshot mark Mercury, Venus, Saturn, Uranus and Neptune; Jupiter is direct.
- **The ℞ face (2026-12-07):** the app draws the bundled Noto Sans ℞ (sans); the screenshot shows a serifed one.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
