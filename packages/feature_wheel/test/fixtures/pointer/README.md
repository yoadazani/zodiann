# Pointer references (ZOD-WHL-009)

Four Chrome renderings of the design kit's pointer line, pointer triangle and
centre dot (`kit.js` `wheelSVG`, everything else hidden), at 644 x 656 px,
R = 300 px, centre (322, 334), `pointerLon` 227.05. They are **generated**
visual references, not designer assets; `kit.css` and MASTER.md stay
authoritative.

Regenerate only when a kit file changes (the manifest holds their SHA-256):

    fvm dart run tool/wheel/render_pointer_references.dart

`test/canvas/pointer_fidelity_test.dart` compares the Flutter render of
`PointerLayer` with them in three windows (triangle, line, dot): the ink's
bounding box (1 px on each edge) and the mean absolute difference over the
windows.

## Measured 2026-12-06 (Chrome 158.0.8127.37, headless, Windows)

| Case | mean | worst box edge px |
|---|---|---|
| desktop dark | 0.035 | 0 |
| desktop light | 0.015 | 0 |
| compact dark | 0.038 | 0 |
| compact light | 0.015 | 0 |

Ceilings for the mean are the worst value x 1.5, rounded up to 0.05.
