# ZOD-ABT-003 - Build the Method settings table

## Metadata

- **ID:** ZOD-ABT-003
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** In Progress (criterion 1 live node/source clause open until ZOD-SET-006)
- **Scope:** MVP

## Description

Build the table documenting the fixed computation parameters (viewpoint, position type, reference frame, node, time, date range, retrograde rule).

## Implementation Details

- Rows exactly mirror "Computation settings that must be fixed and documented": Viewpoint (Geocentric), Position type (Apparent), Reference frame (Ecliptic and equinox of date, tropical, no extra precession), Lunar node (Mean), Time (local → UTC → terrestrial time via ΔT), Date range (per packaged files, pulls the value decided in [ZOD-FND-011](../foundations-architecture/ZOD-FND-011-decide-and-document-the-ephemeris-data-file-coverage-range.md)), Retrograde (by sign of speed).
- Where the spec leaves a value open (e.g., exact date range), show the spec's own non-invented phrasing ("the coverage of the packaged data files") per D22's explicit no-invented-specifics rule, until [ZOD-FND-011](../foundations-architecture/ZOD-FND-011-decide-and-document-the-ephemeris-data-file-coverage-range.md)'s decision is finalized and can replace it with a concrete range.

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` "Method settings" table; `design-reference/zodiann/DESIGN_DECISIONS.md` D22.

## Acceptance Criteria

- [ ] Table content matches the spec's computation-settings table exactly, including the currently-active ephemeris source/node-type reflecting live settings (per the spec's "the active type is shown clearly in the table and in the export" note).
- [ ] No invented specific value appears where the spec/design intentionally left one open (D22).

## Dependencies

- [ZOD-ABT-001](../about/ZOD-ABT-001-build-the-about-screen-hero.md) — Build the About screen hero
- [ZOD-FND-011](../foundations-architecture/ZOD-FND-011-decide-and-document-the-ephemeris-data-file-coverage-range.md) — Decide and document the ephemeris data-file coverage range
- [ZOD-SET-006](../settings-persistence/ZOD-SET-006-build-the-wheel-and-computation-panel.md) — Build the "Wheel and computation" panel

## Specification References

- "Computation settings that must be fixed and documented"
- DESIGN_DECISIONS.md D22

## Notes

- **Built on the host and checked on a phone (2026-12-24; plan `docs/plans/ZOD-ABT-003-method-settings-table.md`).** `AboutMethodPanel` shows the seven rows in the mockup's wording (`about.html` `meth`), English and Hebrew, under the Computation sources panel, through the shared `AboutTablePanel` (extracted from ABT-002's panel; its tests are unchanged). Criterion 1 is read as ABT-002 read its own: the same seven rows and meaning as the specification's "Computation settings that must be fixed and documented" table, in the mockup's shorter wording ("Geocentric" without "(from the center of the Earth)", "Lunar node" for "Ascending node", "Mean" for "Mean by default, true as a setting option", "ΔT" for "delta T") and without the Note column. This is a reading, not a change to the criterion.
- **Criterion 1 is open in one clause and belongs to ZOD-SET-006.** The table shows fixed values (Mean node, Geocentric) because the app has no node-type or ephemeris-source setting yet. When ZOD-SET-006 adds them, the Lunar node value (and any source shown) must read the live setting. This task stays In Progress until then; do not mark it Done from the panel alone.
- **Criterion 2 is met.** The Date range row keeps the specification's phrasing ("The coverage of the packaged data files. Outside it, a message replaces the result") and no Method value contains a digit (`about_method_copy_test.dart`), although ZOD-FND-011 fixed the range; the range lives in `SupportedDateRange` only (D22).
- **Hebrew:** "UTC" and "ΔT" sit unisolated inside the Hebrew Time row (the render and the phone show "(ΔT)" at the line start); ZOD-L10-006 now isolates them at render time (`BidiIsolate.latinRuns`), so the Time row reads "UTC" and "ΔT" in order. This task did not wait for it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
