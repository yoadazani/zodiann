# ZOD-XLS-015 PNG/PDF Screen Export (Wheel and Square) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential). Steps use checkbox (`- [ ]`) syntax. No task is independent enough for subagents: each builds on the interface of the one before.

**Goal:** From the Wheel and the Square of Nine screens the user can export an image of the screen's main panel as a PNG or a single-page PDF, in a light or dark theme chosen at export time, independent of the theme the app is running in, and hand it to the existing save/share flow.

**Architecture:** Each feature package gets a small *export view*: a widget that composes the same drawing widgets the live screen uses (the wheel drawing and readout; the square's whole board and legend) at a fixed, scroll-free size, driven by the same providers. The app renders that view off screen, under the chosen theme, into a `ui.Image` with a generic off-screen renderer in `shared_ui`; PNG bytes come from the engine, the PDF is written by a small pure-Dart writer in `shared_export_xlsx` (no new dependency) from the same pixels. The `ExportController` gets a fourth entry point on its shared `_runJob` flow (toast, delivery, errors reused as they are). Both top bars get the export menu entries; a small dialog asks for the theme.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned SDK, called by path; memory "FVM launcher swallows exit codes"), Riverpod 3.5.0, `archive` 4.7.1 (already a dependency, for zlib), `share_plus` (existing delivery).

**Spec:** `assets/zodiann-specification.md` "Other formats" table (line 266: "png or pdf, Square of Nine and zodiac wheel, an image of the screen as displayed, with a choice between the light and dark theme", stage Planned), EX-4 (file name style), EX-6/EX-7 (status toast, share). Task: `docs/development/excel-export/ZOD-XLS-015-implement-png-pdf-screen-export-wheel-and-square.md`. Design: `design-reference/zodiann/screens/01-zodiac-wheel_*`, `02-square-of-nine_*` (the rendered output is compared with them); `MASTER.md` section 5 has no image-export entry point, so the entry point is decision D1, made by the owner.

## Global Constraints

- Commands: `<flutter>` and `<dart>` mean the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter`, `dart`, that folder on `PATH` for nested calls). `gen-l10n` runs in `packages/shared_ui`. Run one package at a time (low memory).
- No new dependency. `shared_export_xlsx` depends only on `archive`, `gann_core`, `flutter` and imports no feature package. No network (NFR-R3 audit untouched: nothing here opens a socket).
- Visible strings go through ARB files, English and Hebrew (L-8). File names are fixed text, enum names and digits; never translated.
- No hard-coded colours or sizes in new UI: tokens only (`ZodiannSurfaces`, `ZodiannSpace`, ...). The export views draw with the theme they are given, nothing else.
- Feature packages do not import each other or the app (ARCH-3). The wheel and square export views live in their own feature; the app composes.
- Heavy work off the UI isolate (ARCH-1) where it can be: PNG encoding runs in the engine, the PDF's compression and writing run in `Isolate.run` with plain bytes. **The widget render itself must run on the UI isolate** (it is a widget tree); it is one off-screen frame, recorded as a deliberate exception (D6).
- Do not commit or push to `main`. Device testing: physical phone only, never overwrite or remove the installed app without approval (memory). Public repo: no device ids in any file.

## Decisions (D)

Owner decisions made on 2026-12-29 (asked, answered):

- **D1 Entry point:** the top bar of both screens. Square: the existing Export action's menu (ZOD-XLS-014) gains "Export image (PNG)" and "Export as PDF" after the two spreadsheet items. Wheel: gets an Export action (primary variant, download icon, same label and menu shape) with the two image items. The wheel's degree-crossings panel keeps its own xlsx/csv button (ZOD-XLS-013) unchanged.
- **D2 Scope of the image:** the main panel only. Wheel: the wheel drawing and the readout under it (what the wheel panel holds, without the interactive drag-mode bar). Square: the **whole** grid at the current size, mode and highlights (not the scrolled part) with the legend below. No controls, no tables, no details panel, no top bar.
- **D3 Theme choice:** after picking PNG or PDF, a small dialog (`ZodiannDialog`, a `ZodiannSegmentedControl` Light / Dark, actions Cancel and Export) asks for the export theme. It opens on the app's *currently resolved* theme (`Theme.of(context).brightness`, so "system" resolves to what is shown). Asked every time; nothing remembered. Cancel does nothing (no toast).
- **D4 PDF writer:** written here, no `pdf` package.

Decided by this plan (the reviewer should challenge these):

- **D5 One render path for both themes.** The export never copies pixels from the live screen: it always builds the export view off screen under `ZodiannTheme.porcelain` or `ZodiannTheme.graphite` (+ `withZodiannScript` for the locale's typography, as `app.dart` does). Same-theme and other-theme exports therefore go through identical code, which is what makes criterion 2 true by construction, and the output does not depend on scroll position or window size. Criterion 1 ("matches the live screen") holds because the export view reuses the live drawing widgets and providers; a test compares them.
- **D6 Off-screen renderer** (`shared_ui`, generic, no app knowledge): `Future<ui.Image> renderWidgetToImage({required Widget widget, required Size logicalSize, required double pixelRatio})`. It builds a private `RenderView` + `PipelineOwner` + `BuildOwner` (the standard off-screen technique), runs build, layout, compositing bits and paint once, calls `toImage` on a `RenderRepaintBoundary`, then unmounts the tree so no ticker, timer or listener outlives it. The caller wraps the widget in everything it needs (theme, localizations, media query, `UncontrolledProviderScope` with the app's container).
- **D7 Size and sharpness.** The export view has a fixed logical width: wheel 1080; square: the grid at `exportCellSize` 28 logical px plus 2 x 24 padding (61 x 61 is 1,732 wide, 7 x 7 is 244 wide, raised to a 720 minimum, content centred). `pixelRatio` is 2, lowered so that neither side exceeds 4,096 pixels. The PDF page is the image's size in points at 72 dpi / pixelRatio, so it is one page, never split.
- **D8 What is drawn:** the state as shown at the moment of the tap: the wheel's moment, drag-mode-independent drawing, positions and aspect chords; the square's mode, size, anchor, highlights, today mark and selected cell. Not drawn: keyboard focus ring, hover, the wheel's "under the pointer" transient readout (it is empty without a pointer), scrollbars. The surface behind is the theme's `bg` (opaque, so a PDF needs no alpha).
- **D9 File name:** `gann-square-of-nine_<mode>_<size>x<size>_<light|dark>.png|pdf` (the xlsx name, EX-4, with the theme in place of nothing, so the two exports of one square sit side by side) and `gann-zodiac-wheel_<yyyyMMdd>-<HHmm>_<light|dark>.png|pdf` (the wheel moment as local wall time in the screen's zone). The share-cache cleanup (`export_directory.dart`) matches the prefixes and `.xlsx`/`.csv`; it is extended to the new prefix and the `.png`/`.pdf` extensions, with a test (a leaked image file would otherwise stay in the cache). MIME types `image/png` and `application/pdf` added next to `csvMimeType` in `export_gateways.dart`.
- **D10 No cancel, one at a time:** as for the other exports (the shared in-flight flag; the Export actions and menu items are disabled while one runs). The theme dialog is closed before the job starts.
- **D11 Failures:** a render or encode failure ends as the existing "unexpected" error toast and is reported; nothing new in `ExportFailure`. A grid larger than the pixel cap is handled by D7, not refused.

## Review Focus

- A light export made while the app runs dark is light in every pixel region (background, text, grid lines, legend), and the reverse; a test samples the background and a text pixel in both combinations.
- The 61 x 61 square exports whole (not just the visible scroll window) at a legible size and stays under the pixel cap; a 3 x 3 square does not produce a tiny image.
- Hebrew locale: the readout and legend text render with the Hebrew typography and right-to-left reading; the canvases stay left-to-right (L-6).
- The off-screen tree leaves nothing behind: no ticker or timer still running, no listener on the live providers, after the export ends or throws.
- The PDF opens: header, one page, correct `xref` offsets and `startxref`, image dimensions equal to the page ratio; a structural parser test, plus a manual open on the phone and desktop.
- A fonts-not-loaded or zero-size case ends as an error toast, never a blank image presented as success.

---

## File structure

- Create `packages/shared_ui/lib/src/render/offscreen_render.dart`: `renderWidgetToImage`.
- Create `packages/shared_export_xlsx/lib/src/image/image_pdf.dart`: `buildImagePdf`, `imagePdfBytes` (isolate).
- Create `packages/shared_export_xlsx/lib/src/image/image_file_name.dart`: `ImageExportFormat`, `ExportImageTheme`, `squareImageFileName`, `wheelImageFileName`.
- Create `packages/feature_wheel/lib/src/export/wheel_export_view.dart`: `WheelExportView`.
- Create `packages/feature_square/lib/src/export/square_export_view.dart`: `SquareExportView`, `squareExportSize`.
- Create `apps/astro_mobile/lib/src/export/image/image_export_renderer.dart`: composes the view under the chosen theme and returns the bytes.
- Create `apps/astro_mobile/lib/src/export/image/export_theme_dialog.dart`: the dialog.
- Modify `apps/astro_mobile/lib/src/export/export_controller.dart`: `runImage`, an `ImageRenderer` provider.
- Modify `apps/astro_mobile/lib/src/export_files/export_gateways.dart`, `export_directory.dart`, and where the delivery picks a MIME type.
- Modify `apps/astro_mobile/lib/src/navigation/app_shell.dart`: both screens' menus.
- Modify barrels, `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ regenerated localizations).
- Tests beside each unit; an integration test in `apps/astro_mobile/integration_test/`.

---

### Task 1: The off-screen renderer (`shared_ui`)

**Files:** create `offscreen_render.dart`, export it from the `shared_ui` barrel; test `packages/shared_ui/test/render/offscreen_render_test.dart`.

**Interfaces:**
- Produces: `Future<ui.Image> renderWidgetToImage({required Widget widget, required Size logicalSize, required double pixelRatio})`. Throws `ArgumentError` for a non-positive or non-finite size or ratio, and `StateError` if the widget produced no size.

- [ ] **Step 1: Failing tests** (`flutter test`, `tester.runAsync` around the render):
  - `renders a colored box at pixelRatio 2`: a `ColoredBox(red)` of 10 x 10 gives a 20 x 20 image whose centre pixel is red.
  - `lays the widget out at the given logical size`: a `Align(alignment: topLeft, child: SizedBox(5,5, ColoredBox(blue)))` in a 20 x 10 canvas on a white `ColoredBox`: pixel (2,2) is blue, (12,2) is white.
  - `uses the theme and text it is wrapped in`: the widget is wrapped by the caller in `Theme(ZodiannTheme.graphite)`; a `ColoredBox(color: Theme.of(context).scaffoldBackgroundColor)` reads the graphite background (proves the caller's wrapper reaches the tree).
  - `unmounts the tree`: a widget with a `Ticker`/`AnimationController` in a `StatefulWidget` that records `dispose`; after the future completes, `disposed == true`, and also when the widget's build throws (the future then completes with that error, and dispose still ran for already-built states).
  - `rejects a zero size and a NaN ratio` with `ArgumentError`.
- [ ] **Step 2:** run them, confirm they fail (`renderWidgetToImage` undefined).
- [ ] **Step 3: Implement.** Use `RenderRepaintBoundary` as the root child of a `RenderPositionedBox`, in a `RenderView` with a `ViewConfiguration(logicalConstraints: BoxConstraints.tight(logicalSize), devicePixelRatio: pixelRatio)` and its own `PipelineOwner`; mount with `RootWidget`/`RenderObjectToWidgetAdapter` on a private `BuildOwner`; `buildScope`, `finalizeTree`, `flushLayout`, `flushCompositingBits`, `flushPaint`; `boundary.toImage(pixelRatio: pixelRatio)`; unmount in `finally` by attaching an empty widget and calling `buildOwner.finalizeTree()`. The caller supplies `Directionality`, `MediaQuery`, etc. (documented in the doc comment); the renderer adds none.
- [ ] **Step 4:** run the tests, confirm they pass; `<dart> analyze` and `<dart> format` clean for the package.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-015): off-screen widget renderer`.

### Task 2: The single-page PDF writer and the file names (`shared_export_xlsx`)

**Files:** create `image_pdf.dart`, `image_file_name.dart`, export from the barrel; tests `packages/shared_export_xlsx/test/image/image_pdf_test.dart`, `image_file_name_test.dart`.

**Interfaces:**
- Produces: `Uint8List buildImagePdf({required int widthPx, required int heightPx, required Uint8List rgba, required double pageWidthPt, required double pageHeightPt})`; `Future<Uint8List> imagePdfBytes(...)` with the same parameters, which runs `buildImagePdf` in `Isolate.run` (plain data only, `TransferableTypedData` for `rgba`).
- Produces: `enum ImageExportFormat { png, pdf; String get extension }`, `enum ExportImageTheme { light, dark }`, `String squareImageFileName(SquareMode mode, int size, ExportImageTheme theme, ImageExportFormat format)`, `String wheelImageFileName(DateTime localMoment, ExportImageTheme theme, ImageExportFormat format)`.

- [ ] **Step 1: Failing tests.**
  - PDF: starts with `%PDF-1.4`; ends with `%%EOF`; exactly one `/Type /Page` and one `/Type /Pages` with `/Count 1`; `/MediaBox [0 0 W H]` equals the given points; the image XObject has `/Width`, `/Height`, `/ColorSpace /DeviceRGB`, `/BitsPerComponent 8`, `/Filter /FlateDecode`; inflating its stream gives exactly `widthPx * heightPx * 3` bytes equal to the input's RGB (alpha dropped, the input is opaque; an input with alpha < 255 is composited on white, test with one translucent pixel); every `xref` entry offset points at `N 0 obj`; `startxref` points at `xref`. Throws `ArgumentError` when `rgba.length != widthPx*heightPx*4`.
  - `imagePdfBytes` returns the same bytes as `buildImagePdf` for the same input.
  - Names: `squareImageFileName(SquareMode.dates, 43, dark, png) == 'gann-square-of-nine_dates_43x43_dark.png'`; `wheelImageFileName(DateTime(2026,12,29,9,5), light, pdf) == 'gann-zodiac-wheel_20261229-0905_light.pdf'`; the existing `exportFileName` is untouched (its test still passes); names contain only `[a-z0-9_.-]`.
- [ ] **Step 2:** run, confirm they fail.
- [ ] **Step 3: Implement** both files. The PDF is five objects (catalog, pages, page, content stream `q W 0 0 H 0 0 cm /Im0 Do Q`, image XObject); compress RGB with `archive`'s `ZLibEncoder`; build the `xref` from recorded offsets while writing.
- [ ] **Step 4:** tests pass; analyze and format clean. Also run the package's closure audit test (it must still pass: no new dependency).
- [ ] **Step 5: Commit** `feat(ZOD-XLS-015): single-page image PDF writer and image file names`.

### Task 3: The wheel and square export views (feature packages)

**Files:** create `wheel_export_view.dart` (feature_wheel), `square_export_view.dart` (feature_square), export from the barrels; tests `packages/feature_wheel/test/export/wheel_export_view_test.dart`, `packages/feature_square/test/export/square_export_view_test.dart`.

**Interfaces:**
- Produces: `class WheelExportView extends ConsumerWidget` (no parameters; reads `wheelStateProvider`, `wheelEphemerisProvider` and the zone the live screen reads) and `const double wheelExportWidth = 1080`.
- Produces: `class SquareExportView extends ConsumerWidget` and `Size squareExportSize(int size)` (D7: `max(720, size * 28 + 48)` wide; height from the grid, the legend and the padding, measured once by the implementer and pinned by the test).
- Both draw on the theme's `bg`, have no scrolling or gesture widget, no focus node, no ticker.

- [ ] **Step 1: Failing tests** (pump inside a `ProviderScope` with the screens' test overrides, as the existing screen tests do):
  - wheel: `shows the same body markers and readout rows as WheelScreen` (find the same `WheelDrawing`/`WheelReadoutPanel` descendants for the same state; the export has no `WheelDragModeBar` and no `Scrollable`).
  - wheel: `a state with a failed body still shows the failed-body line` (the drawing's own notice is kept).
  - square: `draws the whole grid for 61 x 61` (the board's size is the full `SquareGridGeometry.gridSize`, no `Scrollable` ancestor, so no part is clipped) and `for 3 x 3` (width is the 720 minimum, grid centred).
  - square: `keeps the selected cell and today's mark, and draws no focus ring`.
  - both: `follow the theme they are given`: pumped once under graphite and once under porcelain, the background colour sampled from `Theme.of(context)` differs and no colour literal is read (a grep-style architecture test over the two new files rejects `Color(0x` and `Colors.`).
- [ ] **Step 2:** run, confirm the failures.
- [ ] **Step 3: Implement.** Wheel: `WheelDrawing` in a `ConstrainedBox(maxWidth: 720)` centred (same maximum as `_stageMaxWidth` in the live screen, reused through a shared constant rather than copied), then the divider and `WheelReadoutPanel` as the phone layout builds them. Square: `SquareTodayHost` + `SquareBoard(cellSize: 28)` + `SquareLegend`, in `Directionality(ltr)` as the canvas already does. If `SquareBoard`/`WheelDrawing` carry interactive state that cannot be switched off, add a minimal `interactive: false` parameter to that widget (a focused change, default unchanged, with a test that the default is unchanged) rather than copying its drawing code.
- [ ] **Step 4:** tests pass; run each feature's whole test directory once (regression: the live screens did not change); analyze and format.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-015): wheel and square export views`.

### Task 4: Render, encode and the controller entry point (app)

**Files:** create `image_export_renderer.dart`; modify `export_controller.dart`, `export_gateways.dart`, `export_directory.dart`, the delivery's MIME lookup; tests `apps/astro_mobile/test/export/image/image_export_renderer_test.dart`, `export_controller_image_test.dart`, additions to the export-files tests.

**Interfaces:**
- Consumes: Tasks 1 to 3.
- Produces: `enum ImageExportTarget { wheel, square }`; `typedef ImageRenderer = Future<Uint8List> Function({required ImageExportTarget target, required ExportImageTheme theme, required ImageExportFormat format, required ProviderContainer container, required Locale locale})`; `final Provider<ImageRenderer> imageRendererProvider` (default is the real renderer; tests override it); `Future<void> ExportController.runImage(ZodiannLocalizations l, ImageExportTarget target, ExportImageTheme theme, ImageExportFormat format)`.
- The real renderer: wraps the target's view in `UncontrolledProviderScope(container)`, `Localizations` (the app's delegates and `locale`), `Theme(withZodiannScript(porcelain|graphite, ZodiannScript.forLocale(locale)))`, `MediaQuery(size, devicePixelRatio, textScaler: linear(1))` (the user's text scale is not applied: the image has a fixed layout), `Directionality(locale's direction)`; calls `renderWidgetToImage` (D6, D7), then `toByteData(format: png)` for PNG, or raw RGBA into `imagePdfBytes` for PDF; disposes the image.

- [ ] **Step 1: Failing tests.**
  - renderer, wheel and square, each in the four combinations (app theme light/dark x export theme light/dark): the PNG decodes to the expected size (`wheelExportWidth * 2` wide; the square's `squareExportSize` x2, capped at 4,096), the corner pixel is the export theme's `bg` (porcelain or graphite token), never the app theme's, and a pixel inside a text glyph region of the readout/legend is not the background. This is acceptance criterion 2.
  - renderer: `matches the live panel` (criterion 1): for one fixed state, render the export view and render the same drawing widgets through a plain `RepaintBoundary.toImage` at the same size in the same theme; the images' drawing regions are pixel-identical.
  - renderer: PDF format returns bytes starting `%PDF-`; Hebrew locale renders (non-empty, different from the English bytes); the 61 x 61 square's longest side is <= 4,096 px.
  - renderer: `leaves no listener or ticker` (container's provider listener count unchanged after the call; `tester.binding` reports no scheduled frame or active ticker).
  - controller: `runImage` shows the preparing toast with the file name, then Saved with Share; the saved `ExportFile` name is `squareImageFileName(...)`/`wheelImageFileName(...)`; it does nothing while another export runs; a renderer that throws ends as the unexpected error toast, reports it, and frees the controller; the Excel and CSV entry points still pass their existing tests.
  - export files: `exportDirectory` cleanup deletes `gann-zodiac-wheel_*.png|pdf` and `gann-square-of-nine_*_dark.png` and still ignores a backup copy and unrelated files; MIME type lookup gives `image/png` and `application/pdf`.
- [ ] **Step 2:** run, confirm the failures.
- [ ] **Step 3: Implement** the renderer and `runImage` on `_runJob` (read the state's moment and zone before the first `await`, as the other entries do; the controller passes `ref.container`-equivalent: a `ProviderContainer` obtained through `ref.container`, so the off-screen tree sees the same state). Extend the file-name prefix check and MIME lookup.
- [ ] **Step 4:** tests pass; run `apps/astro_mobile/test/export` and `test/export_files` in full; analyze and format.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-015): render the screen to PNG or PDF and export it`.

### Task 5: The theme dialog, the menus and the strings

**Files:** create `export_theme_dialog.dart`; modify `app_shell.dart`, the ARB files; tests `apps/astro_mobile/test/export/image/export_theme_dialog_test.dart`, additions to `test/navigation/app_shell_test.dart`.

**Interfaces:**
- Produces: `Future<ExportImageTheme?> showExportThemeDialog(BuildContext context)` (null on Cancel or barrier dismiss; opens on `Theme.of(context).brightness`).
- New strings (en and he): `actionExportMenuImagePng` "Export image (PNG)", `actionExportMenuPdf` "Export as PDF", `exportThemeTitle` "Export theme", `exportThemeMessage` "Choose how the image looks, whatever the app is showing.", `exportThemeLight`, `exportThemeDark`, `exportThemeConfirm` "Export", and the cancel text (reuse the existing common Cancel if there is one; check before adding).

- [ ] **Step 1: Failing tests.**
  - dialog: opens on Dark in a dark app and on Light in a light app; choosing the other segment and tapping Export returns it; Cancel and Escape return null; the segmented control is reachable by keyboard and labelled for a screen reader; the Hebrew dialog lays out right to left.
  - shell, square: the menu lists the four items in order; "Export image (PNG)" opens the dialog and, on Export, calls the renderer override with `(square, chosenTheme, png)`; Cancel makes no call and shows no toast; the items are disabled while an export runs; the two existing items still behave as before.
  - shell, wheel: the top bar now has the Export action with the two image items; no spreadsheet items; Save is not added; the other routes' actions are unchanged.
- [ ] **Step 2:** run, confirm the failures.
- [ ] **Step 3: Implement** the dialog (`ZodiannDialog`, `ZodiannSegmentedControl<ExportImageTheme>`, `ZodiannButton` actions, via the existing `showZodiannDialog` route helper) and the shell wiring; add the ARB strings and run `gen-l10n`.
- [ ] **Step 4:** tests pass; run `apps/astro_mobile/test/navigation` and `packages/shared_ui` l10n tests (a missing Hebrew key fails them); analyze and format.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-015): image export menu entries and theme dialog`.

### Task 6: Device and visual verification, review fixes

**Files:** integration test `apps/astro_mobile/integration_test/image_export_test.dart`; the task file's Notes; no production code unless a defect is found (test first).

- [ ] **Step 1:** write the integration test: on the Square and the Wheel, run the menu, pick the opposite theme to the app's, and check the delivery received a PNG with the right signature and size and a PDF that starts with `%PDF-`.
- [ ] **Step 2:** run it on the **physical phone** (no emulator; do not uninstall or overwrite the installed app without the owner's approval: use the project's existing device-test procedure). Record the 61 x 61 export's render time and file sizes (a render over about 1.5 s is reported, not hidden; no budget is set for this task).
- [ ] **Step 3:** compare the exported PNGs (all four screen/theme pairs, English, and one Hebrew) with `design-reference/zodiann/screens/01-zodiac-wheel_*` and `02-square-of-nine_*` for the same theme; open one PDF on the phone and on the desktop. Record what matches and any difference, in the task Notes.
- [ ] **Step 4:** the whole-branch review by a fresh reviewer; fix important findings test first.
- [ ] **Step 5: Commit** `test(ZOD-XLS-015): device test of the image export`.

### Task 7: Documentation

- [ ] Tick the task's acceptance criteria only as verified (criterion 1 needs the design comparison of Task 6, criterion 2 the Task 4 tests and the device run); status in the task file and `docs/development/TASKS.md`; the spec's "Other formats" row stage stays as the owner decides (do not edit the spec); `docs/PROGRESS.md` (plan path, decisions D1 to D11, verification commands and results with the head commit, Git State, Next Recommended); `docs/privacy/dependency-audit.md` needs no change (no dependency), state that in PROGRESS. Commit `docs(ZOD-XLS-015): ...`, push, open the PR, record the PR link (workflow Section 8).

---

## Risks and open items

- **Off-screen widgets that need a live tree.** `SquareBoard`/`WheelDrawing` may assume a focus tree, a ticker provider or a `Scrollable` ancestor. Task 3 handles it with an `interactive: false` switch or by composing the canvases directly; if neither is small, stop and report before widening scope.
- **Fonts and glyphs.** The off-screen tree uses the same bundled fonts, but the first frame must not run before they are loaded; the app's fonts are loaded at start-up, and the Task 4 test checks a glyph region is not blank.
- **UI-isolate work.** The render is one frame of the export view on the UI isolate (D6, ARCH-1 exception); Task 6 measures it. If it janks, a follow-up (not this task) is frame-slicing.
- **The spec stage column** says "Planned"; changing it is the owner's call after this ships.
- **Memory.** A 61 x 61 image is about 4,096 x 4,096 x 4 = 64 MB as RGBA, twice for the PDF path; the cap in D7 bounds it. Measured on the phone in Task 6.
