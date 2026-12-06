# Positions table references (ZOD-WHL-018)

Chrome's **measurement** of the design kit's positions table
(`_source/wheel.html`, the real page in an iframe so its media queries see the
case's width), at 1440 (desktop), 1000 (tablet) and 390 px (phone), English,
dark. `positions_table.json` holds, for each case, the boxes of the panel head,
header, columns, glyph boxes, text, rows and the selected bar, in CSS pixels
relative to the positions panel's top-start corner (so the panel's 1 px border
is the first pixel). They are **generated** references, not designer assets;
`kit.css`, `wheel.html` and MASTER.md stay authoritative.

Regenerate only when a kit file changes (the manifest holds their SHA-256):

    fvm dart run tool/wheel/render_positions_table_references.dart

`test/table/wheel_positions_table_fidelity_test.dart` compares the Flutter
table with them: the left edge of the body glyph box and name, the sign glyph
box and name, the position and the motion, the first row's distance from the
table's top, and the height of the eleven rows.

The kit's `.tbl` is an auto-layout table, so its column widths follow its text;
the Flutter table declares flex shares (3.1 / 2.6 / 1.75 / 2.55, and on a phone
4.9 / 1.85 / 3.2) read from these measurements. Column left edges are therefore
compared within a tolerance, the glyph boxes, gaps and rows more closely.

## Measured 2026-12-06 (Chrome 158.0.8127.37, headless, Windows; fonts: Regular)

Flutter minus Chrome, in px.

| Case | body glyph | body name | sign glyph | sign name | position | motion | first row top | rows height |
|---|---|---|---|---|---|---|---|---|
| desktop | 0.00 | 0.00 | 0.31 | 0.31 | 0.51 | -0.51 | 0.11 | -1.00 |
| tablet | 0.00 | 0.00 | -0.50 | -0.50 | 1.20 | 2.56 | 0.11 | -1.00 |
| phone | 0.00 | 0.00 | -0.01 | | 0.24 | | 0.11 | -1.00 |

Ceilings are the worst value x 1.5, rounded up to 0.5: 4.0 px for the column
left edges (worst 2.56) and 1.5 px for the fixed parts (worst 1.00).

The rows height is one pixel short because `ZodiannTableRow` draws its last
row 1 px shorter (no divider; ZOD-UI-010), where the kit's last row is 44 px.
That is the shared table's rule, not this task's.
