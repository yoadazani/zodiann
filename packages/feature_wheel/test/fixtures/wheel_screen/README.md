# Wheel screen layout references (ZOD-WHL-025)

Geometry of the design kit's wheel page, measured by headless Chrome from
`design-reference/zodiann/_source/wheel.html`. These are **generated
measurements, not designer assets**: `kit.css`, `wheel.html` and `MASTER.md`
stay authoritative.

- Regenerate: `dart run tool/wheel/render_wheel_screen_references.dart` (the
  pinned SDK called by path, not the `fvm` launcher) from the workspace root
  (needs local Chrome; `CHROME` overrides the path). `manifest.json` holds the
  SHA-256 of the kit files the numbers came from.
- Cases: 1440, 1180, 1101 (desktop), 1000, 834, 701 (tablet), 699, 390 (phone).
  The cases stay off the kit's breakpoints (1100 and 700). The kit's CSS puts
  1100 in the tablet layout and 700 in the phone layout; the app follows
  MASTER §6 (desktop from 1100, phone below 700), so 1100 and 700 are
  deliberately not compared.
- Units: CSS pixels, relative to the top-start corner of the kit's `.wl` grid
  (which is the wheel panel's corner).
- `wheel_screen_fidelity_test.dart` pumps `WheelScreen` at the same widths and
  compares each panel's x, y and width, the heights of the wheel, Time and
  Positions panels, the drawing, and the tablet's 250 px readout column, within
  4 px (5 px for y and height, which add up small differences).

## Not compared, and known differences

- **701 and 390:** the kit's page overflows its own content box there (its
  readout and aspect legend have a minimum width), so its numbers are not a
  layout to match. 699 stands for the phone layout.
- **Crossings panel height:** it depends on the rows the kit shows.
- **Wheel panel head:** about 4 px taller than the kit's (ZOD-WHL-010); the
  wheel panel and what sits below it are within the 5 px vertical tolerance.
- **Readout narrower than its position line (about 1100 to 1250 px):** the kit's
  `17°03′ Scorpio` line overflows its column and keeps the kit's height; ours
  wraps the sign name onto a second line, so the wheel panel is 36 px taller at
  1180 and 59 px at 1101, and the crossings panel starts that much lower. Not
  compared at those two widths. Wrapping was kept: an overflowing reading would
  run under the aspect legend.
- **Drag-mode hint at 1101:** it wraps below the control in the 563 px wheel
  panel, so the drawing starts 7 px lower than the kit's. Not compared there.
