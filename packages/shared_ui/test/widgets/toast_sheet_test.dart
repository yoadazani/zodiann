// ZOD-UI-011 Task 1: the five toasts of the design's component sheet
// (design-reference/zodiann/components/components_{dark,light}.png,
// "Feedback"), rendered by ZodiannToast and measured the same way on both
// sides.
//
// The sheet is Chrome's render of kit.css `.toast`: the 1 px `line` border sits
// *inside* the box, so a toast is 645 px wide with its content starting 17 px in
// (border and 16 padding). ZodiannToast paints the 1 px ring *outside* its box
// (MASTER §4, ZodiannElevation.floatingOutline), so a 643 px toast has the same
// 645 px outer width and the dot, text and bar sit at the same offsets from the
// outer edge. The five toasts' fill rows were measured once; all sit at
// x = 65 (outer left edge) and are 645 wide. Each toast is compared on: the box
// height (the sheet's fill height, within 2: Chrome rounds the 19.5 px line
// differently), the dot's colour at its centre, the fill colour, the ring
// colour on the left edge, and, for the two progress toasts, where the accent
// bar starts and how long it is (the 62 % and 18 % fill, within 3 px; within 5
// beside an action: the 44 px tap slot of Stop is about 15 px wider than the
// sheet's text-wide one, so the track, and 18 % of it, is a few px shorter).
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';
import '../support/tag_features.dart';

typedef _Toast = ({
  String name,
  ZodiannToastKind kind,
  String message,
  double? progress,
  String? action,
});

const List<_Toast> _toasts = [
  (
    name: 'preparing',
    kind: ZodiannToastKind.progress,
    message: 'Preparing gann-square-of-nine_dates_17x17.xlsx',
    progress: 0.62,
    action: null,
  ),
  (
    name: 'saved',
    kind: ZodiannToastKind.saved,
    message: 'Saved gann-square-of-nine_dates_17x17.xlsx',
    progress: null,
    action: 'Share',
  ),
  (
    name: 'canceled',
    kind: ZodiannToastKind.canceled,
    message: 'Export canceled',
    progress: null,
    action: null,
  ),
  (
    name: 'failed',
    kind: ZodiannToastKind.error,
    message:
        'Export failed: not enough storage space. Free some space and try '
        'again.',
    progress: null,
    action: null,
  ),
  (
    name: 'computing',
    kind: ZodiannToastKind.progress,
    message: 'Computing crossings for 10 years, 18%',
    progress: 0.18,
    action: 'Stop',
  ),
];

/// The outer left edge of every toast in both sheets, and the toast's width.
const int _sheetLeft = 65;
const int _toastWidth = 643;

typedef _Sheet = ({
  String file,
  ThemeData theme,
  List<int> tops,
  List<int> fillHeights,
  int fillTolerance,
});

final Map<String, _Sheet> _sheets = {
  'dark': (
    file: 'components/components_dark.png',
    theme: ZodiannTheme.graphite,
    tops: [4742, 4818, 4883, 4947, 5012],
    fillHeights: [54, 43, 42, 43, 54],
    fillTolerance: 3,
  ),
  'light': (
    file: 'components/components_light.png',
    theme: ZodiannTheme.porcelain,
    tops: [4725, 4800, 4865, 4930, 4995],
    fillHeights: [53, 43, 43, 43, 54],
    fillTolerance: 6,
  ),
};

int _distance(int a, int b) {
  var d = 0;
  for (final shift in [16, 8, 0]) {
    final diff = (((a >> shift) & 0xFF) - ((b >> shift) & 0xFF)).abs();
    if (diff > d) d = diff;
  }
  return d;
}

void _near(int actual, int expected, int tolerance, String what) {
  expect(
    _distance(actual, expected),
    lessThanOrEqualTo(tolerance),
    reason: '$what: ${hex(actual)} vs the sheet ${hex(expected)}',
  );
}

typedef _Features = ({
  int dot,
  int fill,
  int ring,
  int barStart,
  int barLength,
});

/// Reads one toast whose outer left edge is [left], fill top [top] and fill
/// height [height] (the sheet's, or the render's). The bar is read on the row
/// 40 below the top, only for a progress toast.
_Features _read(
  int Function(int x, int y) argb,
  int left,
  int top,
  int height, {
  required int accent,
  required bool progress,
}) {
  final mid = top + height ~/ 2;
  var barStart = 0;
  var barLength = 0;
  if (progress) {
    var run = 0;
    var runStart = 0;
    for (var x = left + 5; x < left + _toastWidth; x++) {
      if (_distance(argb(x, top + 40), accent) <= 10) {
        if (run == 0) runStart = x;
        run++;
        if (run > barLength) {
          barLength = run;
          barStart = runStart - left;
        }
      } else {
        run = 0;
      }
    }
  }
  return (
    dot: argb(left + 17 + 4, mid),
    fill: argb(left + 4, mid),
    ring: argb(left, mid),
    barStart: barStart,
    barLength: barLength,
  );
}

/// Renders [t] 643 wide on the theme's `surface` and returns its features and
/// box height. The box sits at (20, 20), so its outer left edge is x = 19.
Future<({_Features features, int height})> _render(
  WidgetTester tester,
  ThemeData theme,
  _Toast t,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(700, 140);
  addTearDown(tester.view.reset);
  final surface = theme.extension<ZodiannSurfaces>()!.surface;
  final key = GlobalKey();
  await pumpInApp(
    tester,
    RepaintBoundary(
      key: key,
      child: ColoredBox(
        color: surface,
        child: SizedBox(
          width: 700,
          height: 140,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: _toastWidth.toDouble(),
                child: ZodiannToast(
                  kind: t.kind,
                  message: t.message,
                  progress: t.progress,
                  actionLabel: t.action,
                  onAction: t.action == null ? null : () {},
                  dismissLabel: t.kind == ZodiannToastKind.progress
                      ? null
                      : 'Dismiss',
                  onDismiss: t.kind == ZodiannToastKind.progress ? null : () {},
                ),
              ),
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
  final rect = tester.getRect(find.byType(ZodiannToast));
  final accent = theme.extension<ZodiannSurfaces>()!.accent.toARGB32();
  return (
    features: _read(
      rgba.argb,
      rect.left.round() - 1,
      rect.top.round(),
      rect.height.round(),
      accent: 0xFF000000 | accent,
      progress: t.progress != null,
    ),
    height: rect.height.round(),
  );
}

void main() {
  setUpAll(loadBundledFonts);

  for (final entry in _sheets.entries) {
    group('the ${entry.key} sheet', () {
      late Rgba sheet;
      setUpAll(() async {
        sheet = await decodeDesignPng(entry.value.file);
      });

      for (var i = 0; i < _toasts.length; i++) {
        final t = _toasts[i];
        testWidgets('${t.name} matches', (tester) async {
          final surfaces = entry.value.theme.extension<ZodiannSurfaces>()!;
          final accent = 0xFF000000 | surfaces.accent.toARGB32();
          final want = _read(
            sheet.argb,
            _sheetLeft,
            entry.value.tops[i],
            entry.value.fillHeights[i],
            accent: accent,
            progress: t.progress != null,
          );
          final got = await _render(tester, entry.value.theme, t);
          expect(
            (got.height - entry.value.fillHeights[i]).abs(),
            lessThanOrEqualTo(2),
            reason:
                'height ${got.height} vs the sheet fill '
                '${entry.value.fillHeights[i]}',
          );
          // The light danger is darker than the sheet's (ZOD-NFR-009); only the
          // failed toast's dot moves.
          final darker =
              entry.key == 'light' && t.kind == ZodiannToastKind.error;
          _near(got.features.dot, want.dot, darker ? 32 : 14, 'dot');
          _near(
            got.features.fill,
            want.fill,
            entry.value.fillTolerance,
            'fill',
          );
          _near(got.features.ring, want.ring, 10, 'ring');
          if (t.progress != null) {
            expect(
              (got.features.barStart - want.barStart).abs(),
              lessThanOrEqualTo(2),
              reason:
                  'bar start ${got.features.barStart} vs '
                  '${want.barStart}',
            );
            expect(
              (got.features.barLength - want.barLength).abs(),
              lessThanOrEqualTo(t.action == null ? 3 : 5),
              reason:
                  'bar length ${got.features.barLength} vs '
                  '${want.barLength}',
            );
          }
        });
      }
    });
  }
}
