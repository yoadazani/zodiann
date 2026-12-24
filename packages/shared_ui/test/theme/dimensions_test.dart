// ZOD-UI-003: MASTER.md §4 spacing, radius and control sizes, and §6's
// breakpoints, are the shared_ui constants exactly. Two independent sources:
// MASTER's values (typed in below) and the reference stylesheet the design
// PNGs were rendered from (design-reference/zodiann/_source/kit.css).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

String _kitCss() =>
    File('../../design-reference/zodiann/_source/kit.css').readAsStringSync();

/// The `--name: Npx` declarations of kit.css, as numbers.
Map<String, double> _kitPx(String css) => {
  for (final m in RegExp(
    r'--([a-z0-9-]+)\s*:\s*([\d.]+)px\s*;',
  ).allMatches(css))
    m.group(1)!: double.parse(m.group(2)!),
};

/// The declarations of the first kit.css rule whose selector is [selector].
String _rule(String css, String selector) {
  final match = RegExp('(^|\\n)${RegExp.escape(selector)}\\s*\\{([^}]*)\\}')
      .firstMatch(css);
  expect(match, isNotNull, reason: 'kit.css rule $selector');
  return match!.group(2)!;
}

/// The px value of [property] inside a rule body.
double _px(String body, String property) {
  final m = RegExp('(^|[;{\\s])${RegExp.escape(property)}\\s*:\\s*([\\d.]+)px')
      .firstMatch(body);
  expect(m, isNotNull, reason: property);
  return double.parse(m!.group(2)!);
}

void main() {
  _radioRulesMatchTokens();
  _playRulesMatchTokens();
  _readoutRulesMatchTokens();
  test("the spacing scale is MASTER's 4-based scale", () {
    expect(ZodiannSpace.scale, [4, 8, 12, 16, 20, 24, 32, 40, 48]);
    expect(ZodiannSpace.s1, 4);
    expect(ZodiannSpace.s2, 8);
    expect(ZodiannSpace.s3, 12);
    expect(ZodiannSpace.s4, 16);
    expect(ZodiannSpace.s5, 20);
    expect(ZodiannSpace.s6, 24);
    expect(ZodiannSpace.s8, 32);
    expect(ZodiannSpace.s10, 40);
    expect(ZodiannSpace.s12, 48);
  });

  test("radii follow MASTER's hierarchy", () {
    expect(ZodiannRadius.xs, 3);
    expect(ZodiannRadius.sm, 6);
    expect(ZodiannRadius.md, 8);
    expect(ZodiannRadius.lg, 12);
    expect(ZodiannRadius.xl, 16);
    expect(ZodiannRadius.pill, 999);

    final semantic = <String, (BorderRadius, double)>{
      'cellFrame': (ZodiannRadius.cellFrame, 3),
      'legendSwatch': (ZodiannRadius.legendSwatch, 3),
      'tag': (ZodiannRadius.tag, 6),
      'segmentThumb': (ZodiannRadius.segmentThumb, 6),
      'control': (ZodiannRadius.control, 8),
      'panel': (ZodiannRadius.panel, 12),
      'dialog': (ZodiannRadius.dialog, 16),
      'chip': (ZodiannRadius.chip, 999),
    };
    semantic.forEach((name, value) {
      expect(value.$1, BorderRadius.circular(value.$2), reason: name);
    });

    final scale = [
      ZodiannRadius.xs,
      ZodiannRadius.sm,
      ZodiannRadius.md,
      ZodiannRadius.lg,
      ZodiannRadius.xl,
      ZodiannRadius.pill,
    ];
    for (var i = 1; i < scale.length; i++) {
      expect(scale[i], greaterThan(scale[i - 1]), reason: 'radius step $i');
    }
  });

  test("control and icon sizes are MASTER's", () {
    final sizes = <String, (double, double)>{
      'control': (ZodiannSize.control, 40),
      'controlSmall': (ZodiannSize.controlSmall, 32),
      'segmentThumb': (ZodiannSize.segmentThumb, 32),
      'segmentTrackInset': (ZodiannSize.segmentTrackInset, 3),
      'tableRow': (ZodiannSize.tableRow, 44),
      'iconButton': (ZodiannSize.iconButton, 46),
      'iconButtonSmall': (ZodiannSize.iconButtonSmall, 36),
      'inlineField': (ZodiannSize.inlineField, 36),
      'playButton': (ZodiannSize.playButton, 48),
      'switchWidth': (ZodiannSize.switchWidth, 40),
      'switchHeight': (ZodiannSize.switchHeight, 24),
      'stepper': (ZodiannSize.stepper, 36),
      'panelHead': (ZodiannSize.panelHead, 56),
      'panelHeadPhone': (ZodiannSize.panelHeadPhone, 52),
      'topBar': (ZodiannSize.topBar, 64),
      'topBarPhone': (ZodiannSize.topBarPhone, 60),
      'icon': (ZodiannSize.icon, 20),
      'iconSmall': (ZodiannSize.iconSmall, 16),
      // ZOD-FND-008: MASTER §11 (never below 40), §5 (drawer header 40),
      // §9 (About hero 132).
      'logoMin': (ZodiannSize.logoMin, 40),
      'logoDrawer': (ZodiannSize.logoDrawer, 40),
      'logoAbout': (ZodiannSize.logoAbout, 132),
      // ZOD-SQR-017: MASTER §8.2, kit.css .sq-frame.
      'squareAxisBand': (ZodiannSize.squareAxisBand, 24),
      // ZOD-SQR-020: MASTER §8.1, square.html.
      'squareDetailsColumn': (ZodiannSize.squareDetailsColumn, 360),
      'legendSwatch': (ZodiannSize.legendSwatch, 22),
      'squareDetailsHeadColumn': (ZodiannSize.squareDetailsHeadColumn, 240),
      'squareDetailsNumberPhone': (ZodiannSize.squareDetailsNumberPhone, 38),
      // ZOD-UI-009: MASTER §10 "Tags", kit.css `.tag` (height 24, gap 6)
      // and its 1.5 px inset outline (today, center).
      'tag': (ZodiannSize.tag, 24),
      'tagGap': (ZodiannSize.tagGap, 6),
      'segmentGap': (ZodiannSize.segmentGap, 2),
      'segmentIconGap': (ZodiannSize.segmentIconGap, 6),
      'tagOutline': (ZodiannSize.tagOutline, 1.5),
      'playRing': (ZodiannSize.playRing, 1.5),
      // ZOD-UI-007: kit.css `.switch::after`, `.stepper`, `.chk`.
      'switchThumb': (ZodiannSize.switchThumb, 16),
      'switchThumbInset': (ZodiannSize.switchThumbInset, 3),
      'stepperButtonWidth': (ZodiannSize.stepperButtonWidth, 34),
      'stepperInnerHeight': (ZodiannSize.stepperInnerHeight, 34),
      'stepperGlyph': (ZodiannSize.stepperGlyph, 18),
      'stepperValueMinWidth': (ZodiannSize.stepperValueMinWidth, 52),
      'bodyChipHeight': (ZodiannSize.bodyChipHeight, 34),
      'bodyChipPaddingStart': (ZodiannSize.bodyChipPaddingStart, 10),
      'bodyChipPaddingEnd': (ZodiannSize.bodyChipPaddingEnd, 12),
      'bodyChipGap': (ZodiannSize.bodyChipGap, 8),
      'bodyChipGlyph': (ZodiannSize.bodyChipGlyph, 15),
      // ZOD-WHL-009: wheel.html `.readout`, `.near .chip`.
      'readoutTablet': (ZodiannSize.readoutTablet, 38),
      'readoutGlyph': (ZodiannSize.readoutGlyph, 30),
      'readoutSignName': (ZodiannSize.readoutSignName, 26),
      'readoutSignNamePhone': (ZodiannSize.readoutSignNamePhone, 20),
      'pointerChipHeight': (ZodiannSize.pointerChipHeight, 32),
      'pointerChipPaddingStart': (ZodiannSize.pointerChipPaddingStart, 10),
      'pointerChipPaddingEnd': (ZodiannSize.pointerChipPaddingEnd, 12),
      'pointerChipGlyph': (ZodiannSize.pointerChipGlyph, 15),
      // ZOD-WHL-008: wheel.html `.asp-legend`.
      'aspectLegendSwatchWidth': (ZodiannSize.aspectLegendSwatchWidth, 18),
      'aspectLegendSwatchStroke': (ZodiannSize.aspectLegendSwatchStroke, 2),
      'aspectLegendGap': (ZodiannSize.aspectLegendGap, 6),
      // ZOD-WHL-018: kit.css `.body-cell`, `.sign-cell`.
      'positionsBodyGlyph': (ZodiannSize.positionsBodyGlyph, 17),
      'positionsBodyGlyphBox': (ZodiannSize.positionsBodyGlyphBox, 22),
      'positionsBodyGap': (ZodiannSize.positionsBodyGap, 10),
      'positionsSignGlyph': (ZodiannSize.positionsSignGlyph, 15),
      'positionsSignGlyphBox': (ZodiannSize.positionsSignGlyphBox, 16),
      'positionsSignGap': (ZodiannSize.positionsSignGap, 8),
      // ZOD-WHL-010: wheel drag (not kit values).
      'wheelDragSlop': (ZodiannSize.wheelDragSlop, 12),
      'wheelDragDeadZone': (ZodiannSize.wheelDragDeadZone, 8),
    };
    sizes.forEach((name, value) {
      expect(value.$1, value.$2, reason: name);
    });
  });

  test('drawer sizes are MASTER §5 / kit.css (ZOD-NAV-002)', () {
    expect(ZodiannSize.drawerMaxWidth, 320);
    expect(ZodiannSize.drawerWidthFactor, 0.86);
    expect(ZodiannSize.drawerHead, 76);
    expect(ZodiannSize.navIconColumn, 24);
    expect(ZodiannSize.navIconNudge, 1);
    expect(ZodiannSize.navItemGap, 2);
    expect(ZodiannSize.navActiveBar, 3);
    expect(ZodiannSize.navActiveBarInset, 10);

    final css = _kitCss();
    final drawer = _rule(css, '.drawer');
    expect(drawer, contains('min(320px, 86vw)'));
    expect(_px(_rule(css, '.drawer-head'), 'height'), ZodiannSize.drawerHead);
    expect(_px(_rule(css, '.drawer nav'), 'gap'), ZodiannSize.navItemGap);
    final item = _rule(css, '.nav-item');
    expect(item, contains('grid-template-columns: 24px 1fr'));
    expect(item, contains('gap: 2px var(--s3)'));
    expect(
      _px(_rule(css, '.nav-item svg'), 'margin-top'),
      ZodiannSize.navIconNudge,
    );
    final bar = _rule(css, '.nav-item.on::before');
    expect(_px(bar, 'width'), ZodiannSize.navActiveBar);
    expect(_px(bar, 'top'), ZodiannSize.navActiveBarInset);
    expect(_px(bar, 'bottom'), ZodiannSize.navActiveBarInset);
  });

  test('drawer motion is MASTER §12 (ZOD-NAV-002)', () {
    expect(ZodiannStates.drawerOpenDuration, const Duration(milliseconds: 240));
    expect(
      ZodiannStates.drawerCloseDuration,
      const Duration(milliseconds: 180),
    );
    // Material's drawer fling threshold.
    expect(ZodiannStates.drawerFlingVelocity, 365);
  });

  test("the field gap and halo are kit.css's 6 and 3 px (ZOD-UI-005)", () {
    expect(ZodiannSize.fieldGap, 6.0);
    expect(ZodiannSize.fieldHalo, 3.0);
  });

  test("the hairline is MASTER §4's 1 px rule (ZOD-UI-014)", () {
    expect(ZodiannSize.hairline, 1.0);
  });

  test("the minimum touch target is MASTER §14's 44", () {
    expect(ZodiannSize.minTouchTarget, 44);
  });

  test("breakpoints are MASTER §6's", () {
    expect(ZodiannBreakpoints.tablet, 700);
    expect(ZodiannBreakpoints.desktop, 1100);
    expect(ZodiannBreakpoints.contentMaxWidth, 1440);
  });

  test('kit.css agrees on spacing, radius and controls', () {
    final css = _kitCss();
    final kit = _kitPx(css);
    final expected = <String, double>{
      's1': ZodiannSpace.s1,
      's2': ZodiannSpace.s2,
      's3': ZodiannSpace.s3,
      's4': ZodiannSpace.s4,
      's5': ZodiannSpace.s5,
      's6': ZodiannSpace.s6,
      's8': ZodiannSpace.s8,
      's10': ZodiannSpace.s10,
      's12': ZodiannSpace.s12,
      'r-xs': ZodiannRadius.xs,
      'r-sm': ZodiannRadius.sm,
      'r-md': ZodiannRadius.md,
      'r-lg': ZodiannRadius.lg,
      'r-xl': ZodiannRadius.xl,
      'r-pill': ZodiannRadius.pill,
      'control-h': ZodiannSize.control,
      'control-h-sm': ZodiannSize.controlSmall,
      'tap': ZodiannSize.iconButton,
      'topbar-h': ZodiannSize.topBar,
    };
    expected.forEach((key, value) {
      expect(kit[key], value, reason: 'kit.css --$key');
    });

    final seg = _rule(css, '.seg');
    expect(_px(seg, 'padding'), ZodiannSize.segmentTrackInset, reason: '.seg');
    expect(
      _px(_rule(css, '.seg > span'), 'height'),
      ZodiannSize.segmentThumb,
      reason: '.seg > span',
    );
    expect(_px(_rule(css, '.stepper'), 'height'), ZodiannSize.stepper);
    final sw = _rule(css, '.switch');
    expect(_px(sw, 'width'), ZodiannSize.switchWidth, reason: '.switch');
    expect(_px(sw, 'height'), ZodiannSize.switchHeight, reason: '.switch');
    expect(_px(_rule(css, '.tbl td'), 'height'), ZodiannSize.tableRow);
    // ZOD-UI-007.
    final thumb = _rule(css, '.switch::after');
    expect(_px(thumb, 'width'), ZodiannSize.switchThumb, reason: 'thumb');
    expect(_px(thumb, 'height'), ZodiannSize.switchThumb, reason: 'thumb');
    expect(_px(thumb, 'top'), ZodiannSize.switchThumbInset, reason: 'thumb');
    expect(
      _px(_rule(css, '.stepper button'), 'width'),
      ZodiannSize.stepperButtonWidth,
      reason: '.stepper button',
    );
    expect(
      _px(_rule(css, '.stepper button'), 'font-size'),
      ZodiannSize.stepperGlyph,
      reason: '.stepper button',
    );
    expect(
      _px(_rule(css, '.stepper .v'), 'min-width'),
      ZodiannSize.stepperValueMinWidth,
      reason: '.stepper .v',
    );
    final chk = _rule(css, '.chk');
    expect(_px(chk, 'height'), ZodiannSize.bodyChipHeight, reason: '.chk');
    expect(_px(chk, 'gap'), ZodiannSize.bodyChipGap, reason: '.chk');
    final pad = RegExp(r'padding-inline:\s*(\d+)px\s+(\d+)px').firstMatch(chk);
    expect(pad, isNotNull, reason: '.chk padding-inline');
    expect(double.parse(pad!.group(1)!), ZodiannSize.bodyChipPaddingStart);
    expect(double.parse(pad.group(2)!), ZodiannSize.bodyChipPaddingEnd);
    expect(
      _px(_rule(css, '.chk .glyph'), 'font-size'),
      ZodiannSize.bodyChipGlyph,
      reason: '.chk .glyph',
    );
    final tag = _rule(css, '.tag');
    expect(_px(tag, 'height'), ZodiannSize.tag, reason: '.tag');
    expect(_px(tag, 'gap'), ZodiannSize.tagGap, reason: '.tag');
    expect(_px(tag, 'padding-inline'), ZodiannSpace.s2, reason: '.tag');
  });

  test("the positions table's cell sizes are kit.css's (ZOD-WHL-018)", () {
    final css = _kitCss();
    String rule(String selector) =>
        RegExp('${RegExp.escape(selector)} \\{([^}]*)\\}')
            .firstMatch(css)!
            .group(1)!;
    double px(String block, String property) => double.parse(
      RegExp('$property: (\\d+)px').firstMatch(block)!.group(1)!,
    );
    final bodyCell = rule('.body-cell');
    final bodyGlyph = rule('.body-cell .glyph');
    final signCell = rule('.sign-cell');
    final signGlyph = rule('.sign-cell .glyph');
    expect(px(bodyCell, 'gap'), ZodiannSize.positionsBodyGap);
    expect(px(bodyGlyph, 'width'), ZodiannSize.positionsBodyGlyphBox);
    expect(px(bodyGlyph, 'font-size'), ZodiannSize.positionsBodyGlyph);
    expect(px(signCell, 'gap'), ZodiannSize.positionsSignGap);
    expect(px(signGlyph, 'width'), ZodiannSize.positionsSignGlyphBox);
    expect(px(signGlyph, 'font-size'), ZodiannSize.positionsSignGlyph);
  });

  // ZOD-UI-010. The selected bar's 3 px is an inset shadow in the kit, which
  // cannot be parsed as a property, so it is asserted as a value.
  test("the table's header padding, compact padding and bar", () {
    final css = _kitCss();
    expect(
      _px(_rule(css, '.tbl th'), 'padding'),
      ZodiannSize.tableHeaderPadding,
      reason: '.tbl th padding-block',
    );
    final wheel = File('../../design-reference/zodiann/_source/wheel.html')
        .readAsStringSync();
    expect(
      wheel,
      contains(
        '.pos-panel .tbl th { padding-inline: '
        '${ZodiannSize.tableCompactPadding.toInt()}px; }',
      ),
      reason: 'wheel.html compact padding-inline',
    );
    expect(ZodiannSize.tableHeaderPadding, 10);
    expect(ZodiannSize.tableCompactPadding, 10);
    expect(ZodiannSize.tableSelectedBar, 3);
    expect(css, contains('inset 3px 0 0 var(--accent)'), reason: 'bar width');
  });

  // ZOD-ABT-002: the wrapping, top-aligned table cell's block padding (the
  // About sources table, about.html `.tbl td`). Separate from the header's.
  test("the table cell's block padding", () {
    final about = File('../../design-reference/zodiann/_source/about.html')
        .readAsStringSync();
    expect(
      about,
      contains(
        '.tbl td { white-space: normal; '
        'padding-block: ${ZodiannSize.tableCellBlockPadding.toInt()}px;',
      ),
      reason: 'about.html .tbl td padding-block',
    );
    expect(ZodiannSize.tableCellBlockPadding, 10);
  });

  // ZOD-UI-013: the dialog's width, padding and gaps (kit.css `.dialog`).
  test("the dialog's width, padding and gaps are the kit's", () {
    final css = _kitCss();
    final kit = _kitPx(css);
    final dialog = _rule(css, '.dialog');
    expect(_px(dialog, 'width'), ZodiannSize.dialogWidth, reason: '.dialog');
    expect(ZodiannSize.dialogWidth, 420);
    expect(dialog, contains('padding: var(--s6)'));
    expect(kit['s6'], ZodiannSpace.s6);
    expect(dialog, contains('border-radius: var(--r-xl)'));
    expect(kit['r-xl'], ZodiannRadius.xl);
    expect(_rule(css, '.dialog h3'), contains('margin-bottom: var(--s2)'));
    final actions = _rule(css, '.dialog .actions');
    expect(actions, contains('gap: var(--s2)'));
    expect(actions, contains('margin-top: var(--s6)'));
    expect(actions, contains('justify-content: flex-end'));
    expect(kit['s2'], ZodiannSpace.s2);
  });
}

// ZOD-UI-008: the radio list's dot, borders, row padding and badge size are
// settings.html's `.radio` rules (the kit has no radio of its own).
void _radioRulesMatchTokens() {
  test("the radio list's tokens are settings.html's `.radio` rules", () {
    final html = File('../../design-reference/zodiann/_source/settings.html')
        .readAsStringSync();
    expect(
      html,
      contains(
        '.radio .dot { width: ${ZodiannSize.radioDot.toInt()}px; '
        'height: ${ZodiannSize.radioDot.toInt()}px;',
      ),
      reason: '.radio .dot size',
    );
    expect(
      html,
      contains('border: ${ZodiannSize.radioDotBorder}px solid var(--line)'),
      reason: '.radio .dot border',
    );
    expect(
      html,
      contains(
        '.radio .on .dot { border: '
        '${ZodiannSize.radioDotSelectedBorder.toInt()}px solid var(--accent)',
      ),
      reason: '.radio .on .dot border',
    );
    expect(
      html,
      contains('padding: ${ZodiannSize.radioRowPadding.toInt()}px 0;'),
      reason: '.radio label padding',
    );
    expect(
      html,
      contains('font-size: var(--fs-xs); }'),
      reason: '.radio small uses --fs-xs',
    );
    expect(ZodiannSize.radioBadgeText, 12, reason: '--fs-xs is 12px');
    final kitXs = RegExp(r'--fs-xs:\s*(\d+)px').firstMatch(_kitCss())!.group(1);
    expect(kitXs, '12', reason: 'kit.css --fs-xs');
  });
}

void _readoutRulesMatchTokens() {
  test('the readout sizes are wheel.html\x27s (ZOD-WHL-009)', () {
    final html = File('../../design-reference/zodiann/_source/wheel.html')
        .readAsStringSync();
    final tabletAt = html.indexOf('@media (max-width: 1100px)');
    final phoneAt = html.indexOf('@media (max-width: 700px)');
    expect(tabletAt, greaterThan(0));
    expect(phoneAt, greaterThan(tabletAt));
    final base = html.substring(0, tabletAt);
    final tablet = html.substring(tabletAt, phoneAt);
    final phone = html.substring(phoneAt);

    /// The body of the first rule in [block] whose selector is [selector].
    String rule(String block, String selector) {
      final match = RegExp(RegExp.escape(selector) + r'\s*\{([^}]*)\}')
          .firstMatch(block);
      expect(match, isNotNull, reason: 'wheel.html rule $selector');
      return match!.group(1)!;
    }

    expect(
      _px(rule(base, '.readout .big .glyph'), 'font-size'),
      ZodiannSize.readoutGlyph,
    );
    expect(
      rule(base, '.readout .big .sname'),
      contains('font-size: var(--fs-2xl)'),
    );
    final kit2xl = RegExp(r'--fs-2xl:\s*(\d+)px').firstMatch(_kitCss())!;
    expect(double.parse(kit2xl.group(1)!), ZodiannSize.readoutSignName);
    expect(
      _px(rule(tablet, '.readout .big'), 'font-size'),
      ZodiannSize.readoutTablet,
    );
    expect(
      _px(rule(phone, '.readout .big .sname'), 'font-size'),
      ZodiannSize.readoutSignNamePhone,
    );
    final chip = rule(base, '.near .chip');
    expect(_px(chip, 'height'), ZodiannSize.pointerChipHeight);
    expect(
      chip,
      contains(
        'padding-inline: ${ZodiannSize.pointerChipPaddingStart.toInt()}px '
        '${ZodiannSize.pointerChipPaddingEnd.toInt()}px;',
      ),
    );
    expect(
      _px(rule(base, '.near .chip .glyph'), 'font-size'),
      ZodiannSize.pointerChipGlyph,
    );
  });

  test("the tight segment padding is wheel.html's (ZOD-WHL-015)", () {
    final html = File('../../design-reference/zodiann/_source/wheel.html')
        .readAsStringSync();
    final match = RegExp(RegExp.escape('.seg.steps > span') + r'\s*\{([^}]*)\}')
        .firstMatch(html);
    expect(match, isNotNull, reason: 'wheel.html rule .seg.steps > span');
    expect(
      _px(match!.group(1)!, 'padding-inline'),
      ZodiannSize.segmentTightPadding,
    );
  });

  test('the step label gap is the field gap less the slot above the track', () {
    expect(ZodiannSize.stepLabelGap, ZodiannSize.fieldGap - 2);
  });

  test('the Square controls panel tokens (ZOD-SQR-019)', () {
    expect(ZodiannSize.fieldSlotInset, 2);
    expect(ZodiannSize.summaryRowPaddingBlock, 10);
  });

  test("the square legend's figures are the kit's (ZOD-SQR-018)", () {
    String read(String file) =>
        File('../../design-reference/zodiann/_source/$file').readAsStringSync();
    final css = read('kit.css');
    final html = read('square.html');
    String rule(String selector) {
      final match = RegExp(
        '^${RegExp.escape(selector)} \\{([^}]*)\\}',
        multiLine: true,
      ).firstMatch(css);
      expect(match, isNotNull, reason: 'kit.css rule $selector');
      return match!.group(1)!;
    }

    expect(
      css,
      contains(
        '.legend { display: flex; flex-wrap: wrap; '
        'gap: var(--s3) var(--s5); align-items: center; }',
      ),
    );
    expect(rule('.legend .it'), contains('gap: var(--s2)'));
    expect(rule('.legend .it'), contains('font-size: var(--fs-sm)'));
    expect(
      rule('.legend .sw'),
      contains('width: 22px; height: 22px; border-radius: 3px'),
    );
    expect(rule('.legend .sw'), contains('font-size: 11px; font-weight: 600'));
    for (final line in [
      '.legend { gap: var(--s2) var(--s4); }',
      '.sq-panel .legend-wrap { border-top: 1px solid var(--line-soft); '
          'margin-top: var(--s4); padding-top: var(--s4); }',
      '.sq-panel .legend-wrap { margin-inline: var(--s4); }',
    ]) {
      expect(html, contains(line));
    }
  });

  test("the aspect legend sizes are wheel.html's (ZOD-WHL-008)", () {
    final html = File('../../design-reference/zodiann/_source/wheel.html')
        .readAsStringSync();
    String rule(String selector) {
      final match = RegExp(RegExp.escape(selector) + r'\s*\{([^}]*)\}')
          .firstMatch(html);
      expect(match, isNotNull, reason: 'wheel.html rule $selector');
      return match!.group(1)!;
    }

    expect(_px(rule('.asp-legend'), 'gap'), ZodiannSize.aspectLegendGap);
    expect(
      _px(rule('.asp-legend i'), 'width'),
      ZodiannSize.aspectLegendSwatchWidth,
    );
    expect(
      rule('.asp-legend i'),
      contains('border-top: ${ZodiannSize.aspectLegendSwatchStroke.toInt()}px'),
    );
  });
}

// ZOD-WHL-017: the play button's disc and ring are kit.css's `.play` rules.
void _playRulesMatchTokens() {
  test("the play button's tokens are kit.css's `.play` rules", () {
    final css = File('../../design-reference/zodiann/_source/kit.css')
        .readAsStringSync();
    expect(
      css,
      contains('width: ${ZodiannSize.playButton.toInt()}px; '),
      reason: '.play size',
    );
    expect(
      css,
      contains(
        '.play.on { background: transparent; '
        'border: ${ZodiannSize.playRing}px solid var(--accent)',
      ),
      reason: '.play.on border',
    );
  });
}
