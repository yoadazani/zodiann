# Body marker references (ZOD-WHL-004)

Four Chrome renderings of the design kit's inner disc and body markers
(`kit.js` `wheelSVG`, everything else and ℞ hidden), at 644 x 656 px,
R = 300 px, centre (322, 334), `pointerLon` 227.05, with the kit's own display
spread. They are **generated** visual references, not designer assets;
`kit.css` and MASTER.md stay authoritative.

Regenerate only when a kit file changes (the manifest holds their SHA-256):

    fvm dart run tool/wheel/render_body_marker_references.dart

`test/canvas/body_markers_fidelity_test.dart` compares the Flutter render of
`InnerDiscLayer` and `BodyMarkersLayer` with them, per body: the ink centroid
of the glyph and of the degree label (2 px), the centroid of the dot's own
colour (1 px), ink at the connector's midpoint, and the mean absolute
difference over the annulus `dot - 6 .. connector start + 1` units. The test's
displaced longitudes come from the app's `spreadBodyLongitudes` (ZOD-WHL-005, an
exact port of `kit.js` `spreadDisplay`), so these references check that port.

## Measured 2026-12-05 (Chrome 158.0.8127.37, headless, Windows)

| Case | mean | glyph centroid px | label centroid px | dot centroid px |
|---|---|---|---|---|
| desktop dark | 0.47 | 0.54 | 0.33 | 0.10 |
| desktop light | 0.45 | 0.46 | 0.28 | 0.00 |
| compact dark | 0.73 | 0.62 | 0.21 | 0.15 |
| compact light | 0.76 | 0.56 | 0.25 | 0.08 |

Ceilings for the mean are the worst value x 1.5, rounded up to 0.05.

## The Sun glyph

☉ comes from Noto Sans Symbols 2, the other ten glyphs from Noto Sans
Symbols. Chrome places a fallback glyph on the primary font's baseline;
Flutter used the fallback's metrics, so the Sun sat 4.0 px (desktop) and
7.6 px (compact) high. `BodyMarkersLayer` lays every glyph out with a forced
strut on the primary font, which brings the Sun to 0.01 / 0.59 px and moves no
other glyph. `glyphCentringFactor` and `labelCentringFactor` stay 0.

## Overlaps

- The Sun's dot is covered by the Moon's (both tables), and in the compact
  wheel Saturn's by Neptune's; only the later-drawn dot is judged.
- In the compact wheel the kit's spread swaps the Sun and Moon discs and
  crosses their connectors. That is the kit's behaviour, reproduced here.

## Against the designer's screenshot

By eye, `screens/01-zodiac-wheel_desktop_en_dark.png` and the test's desktop
dark capture agree in disc positions, glyphs, degree labels, connectors and
dots. The screenshot also has ℞ marks (ZOD-WHL-006) and aspect chords
(ZOD-WHL-007), which this layer does not draw.
