# Aspect legend references (ZOD-WHL-008)

Geometry of the design kit's aspect legend and its place against the readout,
measured by headless Chrome from `design-reference/zodiann/_source/wheel.html`.
These are **generated measurements, not designer assets**: `kit.css`,
`wheel.html` and `MASTER.md` stay authoritative.

- Regenerate: `dart run tool/wheel/render_aspect_legend_references.dart` (the pinned SDK called by path, not the `fvm` launcher)
  from the workspace root (needs local Chrome; `CHROME` overrides the path).
  `manifest.json` holds the SHA-256 of the kit files the numbers came from.
- Cases: desktop 1440, tablet 1000, phone 390, each in English and Hebrew.
- Units: CSS pixels. Every box is relative to the `.readout` content box, with
  `x` counted from the **start** edge, so one set of numbers serves both
  directions.
- `aspect_legend_fidelity_test.dart` pumps `WheelReadoutPanel` at the same
  width, in a box of the kit's content width, and compares.

## What the test compares

The legend's x and width, its height, the gap below the readout (tablet and
phone) or its bottom edge against the readout's (desktop), and for each row the
swatch (position and exact 18 x 2 size), the text (start and width) and the
row's y and height, all from the legend's own corner.

Not compared: the readout's own height, and the legend's width on tablet. The
kit's tablet readout overflows its 201 px column (the reading's 38 px degree
sets a 247 px minimum), so the legend there is as wide as the overflow.

## Measured differences (worst case) and the tolerance

Flutter's three rows are 17 px high where the kit's are 17.4 (`12 x 1.45`), so
the legend is 63 px high against 64.17, a worst difference of **1.17 px**. The
tolerance is that value x 1.5 rounded up to 0.5: **2.0 px**. Swatch sizes are
compared exactly. A 1 px change of the row gap or of the swatch width fails the
test (checked by mutation).

## What the kit does that the app does not copy

- Phone: the kit's three columns are `1fr` with a content minimum, so they
  overflow at widths below the sum of the labels (about 327 px of content).
  The app stacks the rows there instead (ZOD-WHL-008, D4).
- Tablet: the overflow described above.
