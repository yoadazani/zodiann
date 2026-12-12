import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');

/// The reference screenshot's values: anchor 15.4.2026, today 9.11.2026 (cell
/// 209), in a zone two hours ahead of UTC.
final _zone = FixedOffsetTimeZone(120);
final _clock = FakeClock(DateTime.utc(2026, 11, 9, 12));

final _raster = GlobalKey();
final _controller = SquareScrollerController();

/// What one render drew: where the board is inside the raster, and its pixels.
typedef _Render = ({Rect board, Uint8List pixels});

Future<void> _pump(
  WidgetTester tester,
  Locale locale, {
  ThemeMode themeMode = ThemeMode.dark,
  double width = 1440,
}) async {
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: SingleChildScrollView(
        child: RepaintBoundary(
          key: _raster,
          child: SquareScroller(controller: _controller),
        ),
      ),
    ),
    size: Size(width, 1400),
    locale: locale,
    themeMode: themeMode,
    overrides: squareOverrides(_clock, zone: _zone),
  );
  await tester.pumpAndSettle();
}

SquareController _notifier(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareScroller)))
        .read(squareStateProvider.notifier);

Future<void> _show(
  WidgetTester tester,
  SquareMode mode,
  int side, {
  int selected = 139,
}) async {
  _notifier(tester)
    ..setMode(mode)
    ..setSize(side)
    ..setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone))
    ..select(selected);
  await tester.pumpAndSettle();
}

/// The board's pixels, cut from a picture of the whole scroller.
Future<_Render> _pixels(WidgetTester tester) async {
  final boundary =
      _raster.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final board = tester
      .getRect(find.byType(SquareBoard))
      .shift(-tester.getTopLeft(find.byKey(_raster)));
  late Uint8List all;
  late int width;
  late int height;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    all = data!.buffer.asUint8List();
    width = image.width;
    height = image.height;
    image.dispose();
  });
  final shown = board.intersect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  final crop = BytesBuilder(copy: false);
  for (var y = shown.top.round(); y < shown.bottom.round(); y++) {
    crop.add(
      Uint8List.sublistView(
        all,
        (y * width + shown.left.round()) * 4,
        (y * width + shown.right.round()) * 4,
      ),
    );
  }
  return (board: board, pixels: crop.takeBytes());
}

int _differingPixels(_Render a, _Render b) {
  var count = 0;
  for (var i = 0; i < a.pixels.length; i += 4) {
    for (var c = 0; c < 4; c++) {
      if (a.pixels[i + c] != b.pixels[i + c]) {
        count++;
        break;
      }
    }
  }
  return count;
}

void _expectSame(_Render english, _Render hebrew, String reason) {
  expect(hebrew.board, english.board, reason: reason);
  expect(english.pixels, isNotEmpty, reason: reason);
  expect(hebrew.pixels.length, english.pixels.length, reason: reason);
  expect(_differingPixels(english, hebrew), 0, reason: reason);
}

SquarePainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(SquareCanvas),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as SquarePainter;

String? _cellFont(WidgetTester tester) =>
    _painter(tester).labels.entries.first.primary.text!.style!.fontFamily;

/// The render under test really is the Hebrew one.
void _expectHebrew(WidgetTester tester, String? englishFont) {
  expect(
    Directionality.of(tester.element(find.byType(SquareScroller))),
    TextDirection.rtl,
  );
  expect(_cellFont(tester), isNot(englishFont));
}

/// Renders [mode] at [side] in English and then, from a fresh tree, in Hebrew.
Future<void> _compare(
  WidgetTester tester,
  SquareMode mode,
  int side, {
  int selected = 139,
  ThemeMode themeMode = ThemeMode.dark,
  double width = 1440,
}) async {
  await tester.pumpWidget(const SizedBox());
  await _pump(tester, _en, themeMode: themeMode, width: width);
  await _show(tester, mode, side, selected: selected);
  final englishFont = _cellFont(tester);
  final english = await _pixels(tester);

  await tester.pumpWidget(const SizedBox());
  await _pump(tester, _he, themeMode: themeMode, width: width);
  await _show(tester, mode, side, selected: selected);
  _expectHebrew(tester, englishFont);
  _expectSame(english, await _pixels(tester), '$mode, side $side');
}

void main() {
  setUpAll(loadCellFonts);

  for (final mode in SquareMode.values) {
    testWidgets('SQ-21: the square is the same in English and Hebrew ($mode)', (
      tester,
    ) async {
      await _compare(tester, mode, 9, selected: 40);
      await _compare(tester, mode, 17);
    });
  }

  testWidgets('SQ-21: the light theme too', (tester) async {
    await _compare(tester, SquareMode.dates, 17, themeMode: ThemeMode.light);
    expect(
      Theme.of(tester.element(find.byType(SquareCanvas))).brightness,
      Brightness.light,
    );
  });

  testWidgets('SQ-21: the phone\'s clipped view too', (tester) async {
    await _compare(tester, SquareMode.dates, 17, width: 390);
  });

  testWidgets(
    'SQ-21: switching the language on screen draws the Hebrew square',
    (tester) async {
      await _pump(tester, _en);
      await _show(tester, SquareMode.dates, 17);
      final englishFont = _cellFont(tester);
      final englishLabels = _painter(tester).labels;
      final english = await _pixels(tester);

      await _pump(tester, _he);
      _expectHebrew(tester, englishFont);
      expect(_painter(tester).labels, isNot(same(englishLabels)));
      _expectSame(english, await _pixels(tester), 'switched');
    },
  );

  testWidgets('the comparison sees a difference', (tester) async {
    await _pump(tester, _en);
    await _show(tester, SquareMode.dates, 17);
    final before = await _pixels(tester);
    _notifier(tester).select(140);
    await tester.pumpAndSettle();
    expect(_differingPixels(before, await _pixels(tester)), greaterThan(0));
  });

  testWidgets('SQ-21: a reveal goes to the same place in Hebrew', (
    tester,
  ) async {
    final places = <(double, double)>[];
    for (final locale in [_en, _he]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, locale, width: 390);
      await _show(tester, SquareMode.numbers, 13, selected: 40);
      _controller.reveal(6);
      await tester.pumpAndSettle();
      final scroll = tester
          .widget<SingleChildScrollView>(
            find.byWidgetPredicate(
              (w) =>
                  w is SingleChildScrollView &&
                  w.scrollDirection == Axis.horizontal,
            ),
          )
          .controller!
          .position;
      expect(scroll.pixels, greaterThan(0), reason: '$locale');
      expect(
        scroll.pixels,
        lessThan(scroll.maxScrollExtent),
        reason: '$locale',
      );
      final cell = SquareGridGeometry(side: 13, cellSize: 38).cellRectFor(6);
      places.add((
        scroll.pixels,
        tester.getTopLeft(find.byType(SquareCanvas)).dx + cell.center.dx,
      ));
    }
    expect(places.last, places.first);
  });
}
