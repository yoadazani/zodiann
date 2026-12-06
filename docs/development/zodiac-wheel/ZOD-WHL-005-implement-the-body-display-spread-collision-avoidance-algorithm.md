# ZOD-WHL-005 - Implement the body display-spread (collision avoidance) algorithm

## Metadata

- **ID:** ZOD-WHL-005
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** In Progress
- **Scope:** MVP

## Description

When two or more bodies are closer than the spread threshold, push their **displayed** glyph discs apart while keeping the true position marked on the scale and inner circle (WH-4).

## Implementation Details

- Desktop threshold: bodies closer than 11° are pushed apart. Compact (phone/tablet) threshold: 16°, per `DESIGN_DECISIONS.md` D6, because a phone needs more room — flagged there as **needing approval** since WH-4 only specifies 11°.
- True position must remain exactly marked on the degree scale and the inner-circle dot ([ZOD-WHL-004](../zodiac-wheel/ZOD-WHL-004-render-body-markers-glyph-degree-label-connector-true-position-dot.md)) regardless of how far the display spreads the glyph.
- Algorithm must handle clusters of 3+ close bodies (visible in the reference screenshot: Moon/Sun/Mercury/Venus cluster near Scorpio).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` (the 4-body cluster near the top of the wheel shows the spread result); `design-reference/zodiann/DESIGN_DECISIONS.md` D6 — **flag to the product owner**: the 16° compact threshold is a documented deviation from WH-4's literal 11°, needs approval before this ships as-is.

## Acceptance Criteria

- [ ] A cluster of 4 bodies within a few degrees of each other spreads into distinct, non-overlapping discs, matching the reference screenshot's cluster layout approach. (Open for the phone: verified for the desktop wheel at 11°, in pixels and against the kit's Chrome render; the compact discs are shown not to overlap at 16°, which is not wired yet, so the phone wheel, spreading at 11°, can still overlap until ZOD-WHL-024.)
- [x] True position (scale tick + inner dot) never moves, only the displayed disc and its connector. (Host: `BodyMarker.longitude` is the port's value at every width; only `displayLongitude` is spread.)
- [x] Compact threshold (16°) is implemented as a named, documented constant distinct from desktop's 11°, pending D6 approval. (`BodySpread.compactSeparation`, defined and unused; `BodySpread.desktopSeparation` is what `WheelScreen` passes at every width.)

## Dependencies

- [ZOD-WHL-004](../zodiac-wheel/ZOD-WHL-004-render-body-markers-glyph-degree-label-connector-true-position-dot.md) — Render body markers (glyph, degree label, connector, true-position dot)

## Specification References

- WH-4
- DESIGN_DECISIONS.md D6

## Notes

- This task touches an item flagged **needing approval** in `design-reference/zodiann/DESIGN_DECISIONS.md` — confirm the interpretation above with the product owner before implementing.

- **From ZOD-WHL-004 (2026-12-05):** set `BodyMarker.displayLongitude`; `BodyMarkersLayer` needs no change. This task owns the legibility of close clusters. The kit's compact spread swaps the Sun and Moon discs and crosses their connectors.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
