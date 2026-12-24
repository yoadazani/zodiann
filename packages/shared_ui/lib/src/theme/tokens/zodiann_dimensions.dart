import 'package:material_ui/material_ui.dart';

// MASTER.md §4 (spacing, radius, controls, icons) and §6 (breakpoints):
// theme-independent layout constants (ZOD-UI-003). All values are logical
// pixels (ARCH-8).
//
// This directory is the only place layout literals are allowed (ARCH-7);
// feature code reads these names instead (guarded by
// test/architecture/no_magic_dimensions_test.dart).

/// The 4-based spacing scale (MASTER §4).
abstract final class ZodiannSpace {
  /// 4.
  static const double s1 = 4.0;

  /// 8.
  static const double s2 = 8.0;

  /// 12.
  static const double s3 = 12.0;

  /// 16. Also the phone gutter, panel gap and panel padding.
  static const double s4 = 16.0;

  /// 20. Also the panel gap and panel padding above phone width.
  static const double s5 = 20.0;

  /// 24. Also the gutter above phone width.
  static const double s6 = 24.0;

  /// 32.
  static const double s8 = 32.0;

  /// 40.
  static const double s10 = 40.0;

  /// 48.
  static const double s12 = 48.0;

  /// The whole scale, smallest first.
  static const List<double> scale = [s1, s2, s3, s4, s5, s6, s8, s10, s12];
}

/// The radius scale and its semantic uses (MASTER §4).
///
/// Square cells themselves have no radius (`BorderRadius.zero`); only their
/// outer frame is rounded ([cellFrame]).
abstract final class ZodiannRadius {
  /// 3.
  static const double xs = 3.0;

  /// 6.
  static const double sm = 6.0;

  /// 8.
  static const double md = 8.0;

  /// 12.
  static const double lg = 12.0;

  /// 16.
  static const double xl = 16.0;

  /// Fully rounded ends (CSS `999px`).
  static const double pill = 999.0;

  /// The square cells' outer frame (MASTER §4).
  static const BorderRadius cellFrame = BorderRadius.all(Radius.circular(xs));

  /// Legend swatches (MASTER §4).
  static const BorderRadius legendSwatch = BorderRadius.all(
    Radius.circular(xs),
  );

  /// Tags (MASTER §4).
  static const BorderRadius tag = BorderRadius.all(Radius.circular(sm));

  /// Segmented-control thumbs (MASTER §4).
  static const BorderRadius segmentThumb = BorderRadius.all(
    Radius.circular(sm),
  );

  /// Buttons and inputs (MASTER §4).
  static const BorderRadius control = BorderRadius.all(Radius.circular(md));

  /// Panels (MASTER §4).
  static const BorderRadius panel = BorderRadius.all(Radius.circular(lg));

  /// Dialogs (MASTER §4).
  static const BorderRadius dialog = BorderRadius.all(Radius.circular(xl));

  /// Chips (MASTER §4).
  static const BorderRadius chip = BorderRadius.all(Radius.circular(pill));
}

/// Control, row and icon sizes (MASTER §4).
abstract final class ZodiannSize {
  /// Buttons and inputs: height.
  static const double control = 40.0;

  /// The input inside a Saved squares row while renaming (`saved.html`
  /// `.item .input.focus { height: 36px }`).
  static const double inlineField = 36.0;

  /// Small buttons and inputs: height.
  static const double controlSmall = 32.0;

  /// Segmented-control thumb: height.
  static const double segmentThumb = 32.0;

  /// Segmented control: the gap between neighbouring segments (kit.css
  /// `.seg` `gap: 2px`).
  static const double segmentGap = 2.0;

  /// Segmented control: the gap between a segment's icon and its label
  /// (kit.css `.seg > span` `gap: 6px`).
  static const double segmentIconGap = 6.0;

  /// Segmented-control track: inset around the thumbs.
  static const double segmentTrackInset = 3.0;

  /// Segmented control with `tightSegments`: a segment's side padding,
  /// ring included (wheel.html `.seg.steps > span`, ZOD-WHL-015). The
  /// default is 12.
  static const double segmentTightPadding = 4.0;

  /// Table rows: height.
  static const double tableRow = 44.0;

  /// Table header: block padding above and below the label (kit.css
  /// `.tbl th` `padding: 10px var(--s4)`).
  static const double tableHeaderPadding = 10.0;

  /// Table cell with `ZodiannTableCellAlign.top`: block padding above and
  /// below the cell's text (about.html `.tbl td { padding-block: 10px }`).
  /// Not [tableHeaderPadding], which is the header's.
  static const double tableCellBlockPadding = 10.0;

  /// Compact table density: inline padding of every cell and header label
  /// (wheel.html's `padding-inline: 10px` below 1100 px; regular is
  /// [ZodiannSpace.s4]).
  static const double tableCompactPadding = 10.0;

  /// The selected table row's accent bar on the start edge (kit.css
  /// `.tbl tr.on td:first-child`, an inset 3 px shadow).
  static const double tableSelectedBar = 3.0;

  /// Hamburger and icon buttons: width and height (the tap target).
  static const double iconButton = 46.0;

  /// Small icon buttons: width and height.
  static const double iconButtonSmall = 36.0;

  /// Play button: circle diameter.
  static const double playButton = 48.0;

  /// Play button: the ring while playing (kit.css `.play.on`).
  static const double playRing = 1.5;

  /// Switch: width.
  static const double switchWidth = 40.0;

  /// Switch: height.
  static const double switchHeight = 24.0;

  /// Switch: the thumb's diameter (kit.css `.switch::after`).
  static const double switchThumb = 16.0;

  /// Switch: the thumb's inset from the inside of the 1 px border (kit.css
  /// `.switch::after` `top: 3px`; the off thumb sits 3 px from the start).
  static const double switchThumbInset = 3.0;

  /// Orb stepper: height.
  static const double stepper = 36.0;

  /// Orb stepper: the height inside the 1 px border (kit.css `.stepper`
  /// `height: 36px` with a border-box, so the buttons are 34 high).
  static const double stepperInnerHeight = stepper - 2 * hairline;

  /// Orb stepper: the width of each − and + button (kit.css
  /// `.stepper button`).
  static const double stepperButtonWidth = 34.0;

  /// Orb stepper: the font size of the − and + glyphs (kit.css
  /// `.stepper button` `font-size: 18px`).
  static const double stepperGlyph = 18.0;

  /// Orb stepper: the least width of the value between the buttons (kit.css
  /// `.stepper .v`).
  static const double stepperValueMinWidth = 52.0;

  /// Body chip: height (kit.css `.chk`).
  static const double bodyChipHeight = 34.0;

  /// Body chip: padding on the start side, next to the glyph (kit.css `.chk`
  /// `padding-inline: 10px 12px`).
  static const double bodyChipPaddingStart = 10.0;

  /// Body chip: padding on the end side, after the label.
  static const double bodyChipPaddingEnd = 12.0;

  /// Body chip: the gap between the glyph and the label (kit.css `.chk`).
  static const double bodyChipGap = 8.0;

  /// Body chip: the glyph's font size (kit.css `.chk .glyph`).
  static const double bodyChipGlyph = 15.0;

  /// Wheel readout: the degree's font size on tablet (wheel.html below
  /// 1100 px; desktop and phone are the display readout roles).
  static const double readoutTablet = 38.0;

  /// Wheel readout: the sign glyph's font size (wheel.html
  /// `.readout .big .glyph`).
  static const double readoutGlyph = 30.0;

  /// Wheel readout: the sign name's font size (MASTER §7.3).
  static const double readoutSignName = 26.0;

  /// Wheel readout: the sign name's font size at phone width (wheel.html).
  static const double readoutSignNamePhone = 20.0;

  /// Wheel readout chip: least height (wheel.html `.near .chip`).
  static const double pointerChipHeight = 32.0;

  /// Wheel readout chip: padding on the start side.
  static const double pointerChipPaddingStart = 10.0;

  /// Wheel readout chip: padding on the end side.
  static const double pointerChipPaddingEnd = 12.0;

  /// Wheel readout chip: the glyph's font size (`.near .chip .glyph`).
  static const double pointerChipGlyph = 15.0;

  /// Aspect legend: the swatch line's width (wheel.html `.asp-legend i`).
  static const double aspectLegendSwatchWidth = 18.0;

  /// Aspect legend: the swatch line's thickness (`.asp-legend i`,
  /// `border-top: 2px`).
  static const double aspectLegendSwatchStroke = 2.0;

  /// Aspect legend: the gap between rows, and between columns on a phone
  /// (`.asp-legend` `gap: 6px`).
  static const double aspectLegendGap = 6.0;

  /// Positions table, Body cell: the glyph's font size (kit.css
  /// `.body-cell .glyph`).
  static const double positionsBodyGlyph = 17.0;

  /// Positions table, Body cell: the glyph's box width (`.body-cell .glyph`).
  static const double positionsBodyGlyphBox = 22.0;

  /// Positions table, Body cell: the gap after the glyph (`.body-cell`).
  static const double positionsBodyGap = 10.0;

  /// Positions table, Sign cell: the glyph's font size (`.sign-cell .glyph`).
  static const double positionsSignGlyph = 15.0;

  /// Positions table, Sign cell: the glyph's box width (`.sign-cell .glyph`).
  static const double positionsSignGlyphBox = 16.0;

  /// Positions table, Sign cell: the gap after the glyph (`.sign-cell`).
  static const double positionsSignGap = 8.0;

  /// Wheel drag: how far outside the outer sign ring a drag may still start
  /// (ZOD-WHL-010). A wheel drag token, not a kit value; it lives here so
  /// layout numbers come from the token files (ARCH-7).
  static const double wheelDragSlop = 12.0;

  /// Wheel drag: the radius about the centre inside which the touch angle is
  /// ignored (ZOD-WHL-010). A wheel drag token, not a kit value (ARCH-7).
  static const double wheelDragDeadZone = 8.0;

  /// Radio list: the dot's diameter (settings.html `.radio .dot`).
  static const double radioDot = 18.0;

  /// Radio list: the dot's border when not selected (`border: 1.5px solid
  /// var(--line)`).
  static const double radioDotBorder = 1.5;

  /// Radio list: the dot's border when selected (`.radio .on .dot`
  /// `border: 5px solid var(--accent)`, which leaves an 8 px hole).
  static const double radioDotSelectedBorder = 5.0;

  /// Radio list: the padding above and below a row's content
  /// (`.radio label` `padding: 8px 0`).
  static const double radioRowPadding = 8.0;

  /// Radio list: the trailing badge's font size (`.radio small`
  /// `font-size: var(--fs-xs)`).
  static const double radioBadgeText = 12.0;

  /// The 1 px rule of borders and head rules (MASTER §1, §4).
  static const double hairline = 1.0;

  /// Field: gap from the label to the input, and from the input to its
  /// error message, and inside the message row (kit.css `.field` gap 6).
  static const double fieldGap = 6.0;

  /// The tallest a select field's menu grows before it scrolls
  /// (ZOD-WHL-020; no design shows it).
  static const double selectMenuMaxHeight = 320.0;

  /// The degree-crossings filter row on desktop (wheel.html's grid
  /// `1.3fr 1fr 1fr 1fr .7fr`, as whole flex factors): Body.
  static const int crossingFiltersBodyFlex = 13;

  /// The filter row's From, To and Sign columns.
  static const int crossingFiltersFlex = 10;

  /// The filter row's Degree column.
  static const int crossingFiltersDegreeFlex = 7;

  /// Degree crossings: the tallest the results grow before they scroll,
  /// header included (wheel.html `.cross-wrap`).
  static const double crossingListMaxHeight = 590.0;

  /// The fade over the bottom of the results while rows remain
  /// (`.cross-wrap::after`).
  static const double crossingFadeHeight = 64.0;

  /// A crossings list row: the padding above and below (`.xrow`).
  static const double crossingRowPaddingBlock = 10.0;

  /// The list row's gap between its two lines (`.xrow` row gap).
  static const double crossingRowLineGap = 2.0;

  /// The list row's body glyph size (`.xrow .glyph`).
  static const double crossingRowGlyph = 18.0;

  /// The list row's body glyph box (`.xrow .glyph`).
  static const double crossingRowGlyphBox = 26.0;

  /// The gap between the sign glyph, degree and mark (`.xrow .deg`).
  static const double crossingRowEndGap = 6.0;

  /// The crossings table's column shares: the widths of the 1390 px desktop
  /// reference. Local date and time.
  static const double crossingTableDateFlex = 345.0;

  /// The crossings table's Body share.
  static const double crossingTableBodyFlex = 292.0;

  /// The crossings table's Sign share.
  static const double crossingTableSignFlex = 305.0;

  /// The crossings table's Degree share.
  static const double crossingTableDegreeFlex = 177.0;

  /// The crossings table's Motion share.
  static const double crossingTableMotionFlex = 271.0;

  /// Step control: from the label to the segmented control's 44 px slot, which
  /// adds the other 2 of [fieldGap] above its 40 px track (ZOD-WHL-015).
  /// The Square's segmented fields use it too (ZOD-SQR-019).
  static const double stepLabelGap = 4.0;

  /// The space a 40 px control's 44 px touch slot leaves below its box; a
  /// text field has no slot and pads by this to line up with one (ZOD-SQR-019).
  static const double fieldSlotInset = (minTouchTarget - control) / 2;

  /// The Square summary row's padding above and below (square.html
  /// `.cells-line` `padding: 10px`).
  static const double summaryRowPaddingBlock = 10.0;

  /// Field: the width of the focus and error halo painted outside the
  /// border (kit.css `0 0 0 3px`; MASTER §10).
  static const double fieldHalo = 3.0;

  /// Panel head: height above phone width, including its 1 px bottom rule.
  static const double panelHead = 56.0;

  /// Panel head: height at phone width, including its 1 px bottom rule.
  static const double panelHeadPhone = 52.0;

  /// Top bar: height above phone width, including its 1 px bottom rule
  /// (MASTER §5; kit.css `--topbar-h`).
  static const double topBar = 64.0;

  /// Top bar: height at phone width, including its 1 px bottom rule
  /// (MASTER §5).
  static const double topBarPhone = 60.0;

  /// Minimum touch target (MASTER §14), in both axes.
  static const double minTouchTarget = 44.0;

  /// Icons in controls.
  static const double icon = 20.0;

  /// Icons in small buttons and fields.
  static const double iconSmall = 16.0;

  /// The logo is never rendered smaller than this: its hairlines blur at
  /// small raster sizes (MASTER §11).
  static const double logoMin = 40.0;

  /// The logo in the drawer header (MASTER §5).
  static const double logoDrawer = 40.0;

  /// The logo in the About hero (MASTER §9).
  static const double logoAbout = 132.0;

  /// The band outside each edge of the Square of Nine that holds its compass
  /// label (MASTER §8.2 "Axis labels", kit.css `.sq-frame`).
  static const double squareAxisBand = 24.0;

  /// The details column beside the square on a desktop (MASTER §8.1,
  /// `square.html` `.sq-layout`).
  static const double squareDetailsColumn = 360.0;

  /// The square legend's swatches (`kit.css` `.legend .sw`).
  static const double legendSwatch = 22.0;

  /// The head's column in the tablet's details strip (MASTER §8.1,
  /// `square.html` `.details`).
  static const double squareDetailsHeadColumn = 240.0;

  /// The cell number's size in the phone's details (`square.html`
  /// `.det-head .n` below 700).
  static const double squareDetailsNumberPhone = 38.0;

  /// Tags: height (MASTER §10 "Tags", kit.css `.tag`).
  static const double tag = 24.0;

  /// Tags: the gap between the mark and the label (kit.css `.tag`).
  static const double tagGap = 6.0;

  /// Tags: the inset outline of the today and centre tags (kit.css
  /// `box-shadow: inset 0 0 0 1.5px`).
  static const double tagOutline = 1.5;

  /// The drawer's maximum width (MASTER §5; kit.css `.drawer`
  /// `width: min(320px, 86vw)`).
  static const double drawerMaxWidth = 320.0;

  /// The drawer's width as a share of the screen's, below which it is
  /// narrower than [drawerMaxWidth] (86 %).
  static const double drawerWidthFactor = 0.86;

  /// The drawer header's height, including its 1 px bottom rule (MASTER §5;
  /// kit.css `.drawer-head`).
  static const double drawerHead = 76.0;

  /// The dialog's width (MASTER §10; kit.css `.dialog`): never wider than the
  /// screen less 2 x [ZodiannSpace.s4] (`max-width: calc(100vw - 32px)`).
  static const double dialogWidth = 420.0;

  /// The drawer item's icon column (kit.css `.nav-item`
  /// `grid-template-columns: 24px 1fr`).
  static const double navIconColumn = 24.0;

  /// The drawer item's icon sits 1 px down (kit.css `.nav-item svg`
  /// `margin-top: 1px`).
  static const double navIconNudge = 1.0;

  /// The banner icon sits 1 px down (kit.css `.banner svg` `margin-top: 1px`).
  static const double bannerIconNudge = 1.0;

  /// The toast's status dot: diameter (kit.css `.toast .dot` `8px`).
  static const double toastDot = 8.0;

  /// The toast's progress bar: height (kit.css `.progress` `height: 3px`).
  static const double toastProgressHeight = 3.0;

  /// The toast's progress bar: corner radius (kit.css `.progress`
  /// `border-radius: 3px`).
  static const double toastProgressRadius = 3.0;

  /// The widest a toast grows, so one does not stretch across a tablet
  /// (ZOD-UI-011 D10; the reference shows only a phone-width list).
  static const double toastMaxWidth = 480.0;

  /// The share of the host's height the toast stack may take before it
  /// scrolls (ZOD-UI-011 D7: half the screen).
  static const double toastMaxHeightFraction = 0.5;

  /// The gap between the drawer list's children and between an item's name
  /// and description (kit.css `.drawer nav` and `.nav-item` `2px`).
  static const double navItemGap = 2.0;

  /// The active drawer item's bar: width (kit.css `.nav-item.on::before`).
  static const double navActiveBar = 3.0;

  /// The active drawer item's bar: inset from the item's top and bottom.
  static const double navActiveBarInset = 10.0;
}

/// The breakpoint widths (MASTER §6), in logical pixels.
///
/// These are the width constants; `ZodiannBreakpoint` is the resolved
/// layout class (phone / tablet / desktop) for a given width.
abstract final class ZodiannBreakpoints {
  /// Tablet starts here; phone is any width below it.
  static const double tablet = 700.0;

  /// Desktop starts here; tablet is any width below it.
  static const double desktop = 1100.0;

  /// The content area never grows wider than this.
  static const double contentMaxWidth = 1440.0;
}
