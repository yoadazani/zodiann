# Aspect chord references (ZOD-WHL-007)

Four Chrome renderings of the design kit's inner disc and aspect chords
(`kit.js` `wheelSVG`, everything else hidden), at 644 x 656 px, R = 300 px,
centre (322, 334), `pointerLon` 227.05, for the kit's sample bodies. They are
**generated** visual references, not designer assets; `kit.css` and MASTER.md
stay authoritative.

Regenerate only when a kit file changes (the manifest holds their SHA-256):

    fvm dart run tool/wheel/render_aspect_chord_references.dart

`test/canvas/aspect_chords_fidelity_test.dart` compares the Flutter render of
`InnerDiscLayer` and `AspectChordsLayer` with them: the mean absolute
difference over the inner disc, and, for each chord whose midpoint is at least
4 px inside the rim, ink at the midpoint in both images with the token's
brightest channel. It also checks that the app finds the same aspects as an
independent copy of `kit.js` `aspectsOf` for the sample bodies. A short chord
whose midpoint is on the rim (Saturn and Neptune across 0 degrees) shares its
pixels with the disc outline, so only the mean covers it.

Four mutants of `AspectChordsLayer` (stroke 4 units instead of 1.3, opacity
0.3, end radius x 0.9, one end moved 6 degrees) each fail the test.

## Measured 2026-12-06 (headless Chrome, Windows)

| Case | mean |
|---|---|
| desktop dark | 0.18 |
| desktop light | 0.17 |
| compact dark | 0.16 |
| compact light | 0.15 |

Ceilings for the mean are the worst value x 1.5, rounded up to 0.05: 0.3, 0.3,
0.25, 0.25.

This is a render comparison against the kit, not a device check: no route to
`WheelDrawing` exists before ZOD-WHL-025.
