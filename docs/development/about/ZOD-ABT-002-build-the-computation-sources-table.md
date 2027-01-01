# ZOD-ABT-002 - Build the Computation sources table

## Metadata

- **ID:** ZOD-ABT-002
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (host and phone)
- **Scope:** MVP

## Description

Build the table listing each position source's role and accuracy, matching Appendix F / "Data sources, in order of priority."

## Implementation Details

- Rows: Swiss Ephemeris (JPL data files) — Primary source — Sub-arcsecond; Swiss Ephemeris (Moshier) — fallback message — Lower than files; astronomy-engine — Backup and test comparison — arcminute or better; JPL Horizons — Reference data for tests only — The reference.
- Contains the Latin-script source names embedded in Hebrew text — explicitly exercises ZOD-L10-006's bidi isolation.

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` "Computation sources" table (exact rows/columns).

## Acceptance Criteria

- [ ] Table content matches the "Data sources, in order of priority" spec table exactly.
- [x] Source names render correctly isolated in the Hebrew build (verified jointly with ZOD-L10-006).

## Dependencies

- [ZOD-ABT-001](../about/ZOD-ABT-001-build-the-about-screen-hero.md) — Build the About screen hero
- ZOD-L10-006

## Specification References

- "Data sources, in order of priority"
- Appendix F
- MASTER.md §9

## Notes

- **Built on the host (2026-12-24; plan `docs/plans/ZOD-ABT-002-computation-sources-table.md`).** `AboutSourcesPanel` shows the four rows in the mockup's wording (`about.html` `src`), English and Hebrew, under the About hero. Criterion 1 is met, read as: the same four rows and meaning as the specification's "Data sources, in order of priority" table, with the wording of the mockup and of this task file (shorter than the specification's) and no Limitation column.
- **Criterion 2 is open and belongs to ZOD-L10-006.** ZOD-ABT-002 and ZOD-L10-006 depend on each other, and ZOD-L10-006 also needs ZOD-L10-004. This task ships plain text; the four Latin names are not isolated in the Hebrew build yet, so a mixed row can show the comma or the word order out of place (seen in the render). ZOD-L10-006 isolates them at render time. This task stays In Progress until then; do not mark it Done from the panel alone.
- **Shared table change.** The table needed top-aligned, wrapping cells (the kit's `.tbl td` here), so `ZodiannTable` and `ZodiannTableRow` gained an opt-in `cellAlign: ZodiannTableCellAlign.top` and a `ZodiannSize.tableCellBlockPadding` token (10). The default is unchanged; ZOD-ABT-003 reuses it.
- **Criterion 2 is met (ZOD-L10-006, 2027-01-01).** Every cell of the table goes through `BidiIsolate.latinRuns` at render time, so `Swiss Ephemeris`, `Moshier`, `astronomy-engine` and `JPL Horizons` are isolated in the Hebrew build. Evidence: the About sweep (glyph positions, 390 and 1440 wide) and the phone check of the table on the side-by-side test package.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
