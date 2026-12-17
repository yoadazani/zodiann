// ZOD-UI-012 criterion 1: the four banners of the design's component sheet
// (design-reference/zodiann/components/components_{dark,light}.png,
// "Feedback"), rendered by ZodiannBanner and measured the same way on both
// sides: the box height, the fill, the border and the icon's colour.
//
// The sheet is Chrome's render of kit.css `.banner`, whose `svg` rule colours
// every banner icon `accent-strong`, the danger banner's too: the inline red
// on the danger banner's wrapper does not reach the icon.
//
// The banners' positions in the sheet were measured once (all four sit at
// x = 730; the box is 45 px high). The light sheet has a faint gradient under
// its panel, so the fill and the border are compared within 5 per channel
// there (2 and 3 in the dark sheet); the border
// is read on the left edge, which falls on a whole pixel in both sheets (the
// top edge of the light sheet is split over two rows). The icon is the pixel
// farthest from the fill inside the icon box, within 28 per channel (a 1.6 px
// stroke is anti-aliased differently in Chrome and Flutter).
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';
import '../support/tag_features.dart';

typedef _Banner = ({
  String name,
  ZodiannBannerVariant variant,
  ZodiannIconData icon,
  String message,
});

final List<_Banner> _banners = [
  (
    name: 'anchor after today',
    variant: ZodiannBannerVariant.neutral,
    icon: ZodiannIcons.info,
    message:
        'The anchor is after today, so there is no today cell to show. '
        'Move the anchor back to see today.',
  ),
  (
    name: 'too far',
    variant: ZodiannBannerVariant.neutral,
    icon: ZodiannIcons.alert,
    message:
        'Today is more than 3,721 cells from the anchor. '
        'The square stopped at the largest size, 61 × 61.',
  ),
  (
    name: 'delta T',
    variant: ZodiannBannerVariant.neutral,
    icon: ZodiannIcons.alert,
    message:
        "Dates this far ahead use a forecast of ΔT, so the Moon's position "
        'is less accurate.',
  ),
  (
    name: 'storage',
    variant: ZodiannBannerVariant.danger,
    icon: ZodiannIcons.alert,
    message:
        'Storage is unavailable. Zodiann keeps working, but changes will not '
        'be saved until storage is free.',
  ),
];

/// The banner box's left edge in both sheets, and its height.
const int _sheetLeft = 730;
const int _boxHeight = 45;

typedef _Sheet = ({
  String file,
  ThemeData theme,
  List<int> tops,
  int fillTolerance,
  int borderTolerance,
});

final Map<String, _Sheet> _sheets = {
  'dark': (
    file: 'components/components_dark.png',
    theme: ZodiannTheme.graphite,
    tops: [4741, 4806, 4871, 4935],
    fillTolerance: 2,
    borderTolerance: 3,
  ),
  'light': (
    file: 'components/components_light.png',
    theme: ZodiannTheme.porcelain,
    tops: [4724, 4788, 4853, 4918],
    fillTolerance: 5,
    borderTolerance: 5,
  ),
};

typedef _Features = ({int fill, int border, int icon});

int _distance(int a, int b) {
  var d = 0;
  for (final shift in [16, 8, 0]) {
    final diff = (((a >> shift) & 0xFF) - ((b >> shift) & 0xFF)).abs();
    if (diff > d) d = diff;
  }
  return d;
}

/// Reads the features of the banner whose top-left corner is ([left], [top]).
_Features _read(int Function(int x, int y) argb, int left, int top) {
  final fill = argb(left + 4, top + 22);
  var icon = fill;
  for (var y = top + 8; y <= top + 36; y++) {
    for (var x = left + 14; x <= left + 34; x++) {
      if (_distance(argb(x, y), fill) > _distance(icon, fill)) {
        icon = argb(x, y);
      }
    }
  }
  return (fill: fill, border: argb(left, top + 22), icon: icon);
}

void _near(int actual, int expected, int tolerance, String what) {
  expect(
    _distance(actual, expected),
    lessThanOrEqualTo(tolerance),
    reason: '$what: ${hex(actual)} vs the sheet ${hex(expected)}',
  );
}

/// Renders [b] on the theme's `surface`, 644 wide like the sheet's, and reads
/// it. The banner's box is found by scanning for the first non-backdrop pixel.
Future<({_Features features, int height})> _render(
  WidgetTester tester,
  ThemeData theme,
  _Banner b,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(700, 200);
  addTearDown(tester.view.reset);
  final surface = theme.extension<ZodiannSurfaces>()!.surface;
  final backdrop = 0xFF000000 | surface.toARGB32();
  final key = GlobalKey();
  await pumpInApp(
    tester,
    RepaintBoundary(
      key: key,
      child: ColoredBox(
        color: surface,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            width: 644,
            child: ZodiannBanner(
              variant: b.variant,
              icon: b.icon,
              message: b.message,
            ),
          ),
        ),
      ),
    ),
    theme: theme,
  );
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  late Rgba rgba;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    rgba = Rgba(image.width, image.height, data!);
    image.dispose();
  });
  var top = 0;
  while (_distance(rgba.argb(60, top), backdrop) < 4) {
    top++;
  }
  var left = 0;
  while (_distance(rgba.argb(left, top + 22), backdrop) < 4) {
    left++;
  }
  var bottom = top + 20;
  while (_distance(rgba.argb(60, bottom), rgba.argb(60, top)) > 8) {
    bottom++;
  }
  return (features: _read(rgba.argb, left, top), height: bottom - top + 1);
}

void main() {
  setUpAll(loadBundledFonts);

  for (final entry in _sheets.entries) {
    group('the ${entry.key} sheet', () {
      late Rgba sheet;
      setUpAll(() async {
        sheet = await decodeDesignPng(entry.value.file);
      });

      for (var i = 0; i < _banners.length; i++) {
        final b = _banners[i];
        testWidgets('${b.name} matches', (tester) async {
          final want = _read(sheet.argb, _sheetLeft, entry.value.tops[i]);
          final got = await _render(tester, entry.value.theme, b);
          expect(
            (got.height - _boxHeight).abs(),
            lessThanOrEqualTo(1),
            reason: 'height ${got.height} vs the sheet $_boxHeight',
          );
          // The light danger is darker than the sheet's (ZOD-NFR-009, D4); only
          // the border (danger at 40 %) moves, by one step more than the sheet
          // tolerance. The fill (danger-soft) and the icon are unchanged.
          final darker =
              entry.key == 'light' && b.variant == ZodiannBannerVariant.danger;
          _near(
            got.features.fill,
            want.fill,
            entry.value.fillTolerance,
            'fill',
          );
          _near(
            got.features.border,
            want.border,
            darker
                ? entry.value.borderTolerance + 1
                : entry.value.borderTolerance,
            'border',
          );
          _near(got.features.icon, want.icon, 28, 'icon');
        });
      }
    });
  }
}
