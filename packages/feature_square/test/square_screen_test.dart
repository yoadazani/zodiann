import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');

const _phone = Size(390, 844);
const _portrait = Size(834, 1194);
const _landscape = Size(1194, 834);
const _desktop = Size(1440, 900);
const _small = Size(320, 568);

final _zone = FixedOffsetTimeZone(120);

/// A screen whose anchor is the reference one from its first frame, so today
/// (cell 209) is not the centre.
final class _Seeded extends SquareController {
  @override
  SquareState build() =>
      SquareState(anchor: anchorAtLocalMidnight(2026, 4, 15, _zone));
}

/// The number in the details' head, which says which cell is shown.
Finder _head(String number) => find.descendant(
  of: find.byType(SquareCellHead),
  matching: find.text(number),
);

/// The screen in a view of [size] under a 64 high top inset, with the
/// reference anchor (15.4.2026) and today (9.11.2026, cell 209).
Future<SquareController> _pump(
  WidgetTester tester, {
  required Size size,
  Locale locale = _en,
  double textScale = 1,
}) async {
  await tester.pumpWidget(const SizedBox());
  tester.view.padding = const FakeViewPadding(top: 64);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpSquare(
    tester,
    const SquareScreen(),
    size: size,
    locale: locale,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(SquareScreen)),
  ).read(squareStateProvider.notifier);
  controller.setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone));
  await tester.pumpAndSettle();
  return controller;
}

SquareState _state(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))
        .read(squareStateProvider);

Future<void> _select(
  WidgetTester tester,
  SquareController controller,
  int cell,
) async {
  controller.select(cell);
  await tester.pumpAndSettle();
}

Rect _controls(WidgetTester tester) =>
    tester.getRect(find.byType(SquareControlsPanel));

/// The panel around the square's scroller.
Rect _square(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.byType(SquareScroller),
        matching: find.byType(ZodiannPanel),
      )
      .first,
);

Rect _details(WidgetTester tester) =>
    tester.getRect(find.byType(SquareCellDetails));

SquareCellDetailsLayout _layout(WidgetTester tester) =>
    tester.widget<SquareCellDetails>(find.byType(SquareCellDetails)).layout;

/// Where cell [n] is drawn.
Rect _cell(WidgetTester tester, int n) {
  final board = find.byType(SquareBoard);
  final rect = SquareGridGeometry(
    side: _state(tester).size,
    cellSize: tester.widget<SquareBoard>(board).cellSize,
  ).cellRectFor(n);
  return rect.shift(tester.getTopLeft(board));
}

/// The cell the board marks as selected.
int? _shown(WidgetTester tester) =>
    tester.widget<SquareCanvas>(find.byType(SquareCanvas)).selectedCell;

ScrollPosition _page(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

ScrollPosition _sideways(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(SquareScroller),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

void main() {
  setUpAll(loadCellFonts);

  testWidgets('phone: controls, details, square, one under the other', (
    tester,
  ) async {
    await _pump(tester, size: _phone);
    expect(_layout(tester), SquareCellDetailsLayout.compact);
    expect(_controls(tester).top, 64 + 12);
    expect(_details(tester).top, _controls(tester).bottom + 16);
    expect(_square(tester).top, _details(tester).bottom + 16);
    for (final r in [_controls(tester), _details(tester), _square(tester)]) {
      expect(r.left, 16);
      expect(r.width, 390 - 32);
    }
  });

  testWidgets('the arrangement changes at 700 and at 1100', (tester) async {
    for (final (width, layout) in [
      (699.0, SquareCellDetailsLayout.compact),
      (700.0, SquareCellDetailsLayout.strip),
      (1099.0, SquareCellDetailsLayout.strip),
      (1100.0, SquareCellDetailsLayout.column),
    ]) {
      final c = await _pump(tester, size: Size(width, 900));
      await _select(tester, c, 139);
      expect(_layout(tester), layout, reason: '$width');
      expect(
        _details(tester).left >= _square(tester).right,
        layout == SquareCellDetailsLayout.column,
        reason: '$width',
      );
    }
  });

  testWidgets('tablet portrait: the strip is above the square', (tester) async {
    await _pump(tester, size: _portrait);
    expect(_layout(tester), SquareCellDetailsLayout.strip);
    expect(_square(tester).top, _details(tester).bottom + 20);
    expect(_details(tester).width, 834 - 48);
    expect(_square(tester).width, 834 - 48);
  });

  testWidgets('landscape and desktop: the panel is beside the square', (
    tester,
  ) async {
    for (final size in [_landscape, _desktop]) {
      final c = await _pump(tester, size: size);
      await _select(tester, c, 139);
      expect(_layout(tester), SquareCellDetailsLayout.column);
      expect(_details(tester).width, 360);
      expect(_details(tester).left, _square(tester).right + 20);
      expect(_details(tester).top, _square(tester).top);
    }
  });

  testWidgets('desktop: a tap does not resize the square', (tester) async {
    await _pump(tester, size: _landscape);
    final width = _square(tester).width;
    final cell = tester.widget<SquareBoard>(find.byType(SquareBoard)).cellSize;
    expect(width, 1194 - 48 - 360 - 20);
    await tester.tapAt(_cell(tester, 2).center);
    await tester.pumpAndSettle();
    expect(_state(tester).pickedCell, 2);
    expect(_square(tester).width, width);
    expect(tester.widget<SquareBoard>(find.byType(SquareBoard)).cellSize, cell);
  });

  testWidgets('desktop: the details stick 20 below the top bar', (
    tester,
  ) async {
    final c = await _pump(tester, size: _landscape);
    await _select(tester, c, 139);
    // Holds while the details are at most 834 - 84 - 24 high.
    expect(_details(tester).height, lessThanOrEqualTo(726));
    final page = _page(tester);
    page.jumpTo(page.maxScrollExtent);
    await tester.pump();
    expect(_details(tester).top, 64 + 20);
  });

  testWidgets('the first frame already shows today, at every width', (
    tester,
  ) async {
    for (final size in [_phone, _portrait, _desktop]) {
      await tester.pumpWidget(const SizedBox());
      await pumpSquare(
        tester,
        const SquareScreen(),
        size: size,
        overrides: [
          ...squareOverrides(
            FakeClock(DateTime.utc(2026, 11, 9, 12)),
            zone: _zone,
          ),
          squareStateProvider.overrideWith(_Seeded.new),
        ],
      );
      expect(_head('209'), findsOneWidget, reason: '$size');
      expect(_shown(tester), 209, reason: '$size');
    }
  });

  testWidgets('no today cell in the square shows the centre', (tester) async {
    final c = await _pump(tester, size: _portrait);
    for (final change in [
      () => c.setMode(SquareMode.numbers),
      () {
        c.setMode(SquareMode.dates);
        c.setAnchor(anchorAtLocalMidnight(2027, 1, 1, _zone));
      },
      () => c.setAnchor(anchorAtLocalMidnight(2020, 1, 1, _zone)),
    ]) {
      change();
      await tester.pumpAndSettle();
      expect(_shown(tester), 1);
      expect(find.byType(SquareCellDetails), findsOneWidget);
      expect(_head('1'), findsOneWidget);
    }
  });

  testWidgets('the selection follows today until a cell is tapped', (
    tester,
  ) async {
    final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
    await pumpSquare(
      tester,
      const SquareScreen(),
      size: _desktop,
      overrides: [
        ...squareOverrides(clock, zone: _zone),
        squareStateProvider.overrideWith(_Seeded.new),
      ],
    );
    clock.now = DateTime.utc(2026, 11, 10, 12);
    await tester.pump(const Duration(minutes: 1));
    expect(_shown(tester), 210);
    expect(_head('210'), findsOneWidget);
    await tester.tapAt(_cell(tester, 2).center);
    await tester.pump();
    clock.now = DateTime.utc(2026, 11, 11, 12);
    await tester.pump(const Duration(minutes: 1));
    expect(_shown(tester), 2);
    expect(_head('2'), findsOneWidget);
  });

  testWidgets('a tap on a cell shows its details', (tester) async {
    await _pump(tester, size: _portrait);
    await tester.tapAt(_cell(tester, 2).center);
    await tester.pumpAndSettle();
    expect(_head('2'), findsOneWidget);
  });

  testWidgets('Hebrew mirrors the panels and keeps the square left to right', (
    tester,
  ) async {
    for (final locale in [_en, _he]) {
      final c = await _pump(tester, size: _desktop, locale: locale);
      await _select(tester, c, 139);
      expect(
        _details(tester).right < _square(tester).left,
        locale == _he,
        reason: '$locale',
      );
      // Cell 2 is west of the centre: on the left in both languages.
      final centre = _cell(tester, 1).center;
      await tester.tapAt(centre - Offset(_cell(tester, 1).width + 1, 0));
      await tester.pumpAndSettle();
      expect(_state(tester).pickedCell, 2, reason: '$locale');
    }
  });

  testWidgets('the page never scrolls sideways at size 61', (tester) async {
    for (final (size, scale) in [
      (_small, 1.0),
      (_small, 2.0),
      (_phone, 1.0),
      (_phone, 2.0),
      (_portrait, 1.0),
      (_landscape, 1.0),
      (_desktop, 1.0),
    ]) {
      for (final locale in [_en, _he]) {
        final c = await _pump(
          tester,
          size: size,
          locale: locale,
          textScale: scale,
        );
        c.setSize(61);
        await _select(tester, c, 3721);
        final at = '$size x$scale $locale';
        expect(tester.takeException(), isNull, reason: at);
        expect(_page(tester).axis, Axis.vertical, reason: at);
        for (final r in [
          _controls(tester),
          _details(tester),
          _square(tester),
        ]) {
          expect(r.left, greaterThanOrEqualTo(0), reason: at);
          expect(r.right, lessThanOrEqualTo(size.width), reason: at);
        }
        for (final element in find.byType(Scrollable).evaluate()) {
          final widget = element.widget as Scrollable;
          if (axisDirectionToAxis(widget.axisDirection) == Axis.vertical) {
            continue;
          }
          expect(
            element.findAncestorWidgetOfExactType<SquareScroller>() != null ||
                element.findAncestorWidgetOfExactType<EditableText>() != null,
            isTrue,
            reason: at,
          );
        }
      }
    }
  });

  testWidgets('Show up to today reveals the cell', (tester) async {
    await _pump(tester, size: _phone);
    await tester.tap(find.text('Show up to today'));
    await tester.pumpAndSettle();
    expect(_state(tester).pickedCell, isNull);
    expect(_shown(tester), 209);
    final cell = _cell(tester, 209);
    expect(cell.top, greaterThanOrEqualTo(64));
    expect(cell.bottom, lessThanOrEqualTo(844));
    expect(cell.left, greaterThanOrEqualTo(0));
    expect(cell.right, lessThanOrEqualTo(390));
  });

  testWidgets('crossing a breakpoint keeps the state', (tester) async {
    final c = await _pump(tester, size: _landscape);
    c.setSize(33);
    // An anchor after today, so the button leaves its message.
    c.setAnchor(anchorAtLocalMidnight(2027, 1, 1, _zone));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show up to today'));
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannBanner), findsOneWidget);
    await _select(tester, c, 5);
    final field = find.descendant(
      of: find.byType(SquareAnchorField),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field, '1/');
    await tester.pumpAndSettle();
    _sideways(tester).jumpTo(200);
    await tester.pumpAndSettle();

    for (final size in [_portrait, _phone]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final at = '$size';
      expect(
        tester.widget<EditableText>(field).controller.text,
        '1/',
        reason: at,
      );
      expect(find.byType(ZodiannBanner), findsOneWidget, reason: at);
      expect(_state(tester).pickedCell, 5, reason: at);
      expect(_state(tester).mode, SquareMode.dates);
      expect(_sideways(tester).pixels, 200, reason: at);
    }
  });

  group('a tap does not move the square', () {
    /// Picks [to] by tapping its cell, from [from], and checks that the square
    /// stayed where it was. Both must be on screen.
    Future<void> tapStill(
      WidgetTester tester,
      int from,
      int to, {
      required double viewHeight,
    }) async {
      await tester.tapAt(_cell(tester, from).center);
      await tester.pumpAndSettle();
      final before = _details(tester).height;
      final target = _cell(tester, to);
      expect(target.center.dy, inInclusiveRange(0, viewHeight), reason: '$to');
      final top = _square(tester).top;
      await tester.tapAt(target.center);
      await tester.pump();
      expect(_shown(tester), to);
      expect(_details(tester).height, isNot(before), reason: '$from-$to');
      expect(_square(tester).top, closeTo(top, 0.001), reason: '$from-$to');
    }

    /// Scrolls the page so the square's panel starts [y] under the view's top.
    Future<void> squareAt(WidgetTester tester, double y) async {
      _page(tester).jumpTo(
        (_page(tester).pixels + _square(tester).top - y).clamp(
          0,
          _page(tester).maxScrollExtent,
        ),
      );
      await tester.pump();
    }

    testWidgets('phone: just in view, mid-page and at the end', (tester) async {
      for (final y in [560.0, 300.0, -1000.0]) {
        final c = await _pump(tester, size: _phone);
        c.setSize(5);
        await tester.pumpAndSettle();
        if (y < 0) {
          _page(tester).jumpTo(_page(tester).maxScrollExtent);
          await tester.pump();
        } else {
          await squareAt(tester, y);
        }
        await tapStill(tester, 2, 25, viewHeight: 844);
        await tapStill(tester, 25, 2, viewHeight: 844);
      }
    });

    testWidgets('tablet: a page that does not scroll', (tester) async {
      final c = await _pump(tester, size: const Size(800, 1280));
      expect(_page(tester).viewportDimension, 1280);
      c.setSize(7);
      await tester.pumpAndSettle();
      expect(_page(tester).maxScrollExtent, 0);
      await tapStill(tester, 1, 7, viewHeight: 1280);
      await tapStill(tester, 7, 1, viewHeight: 1280);
    });

    testWidgets('desktop: scrolled to the end, both panels taller than the '
        'square', (tester) async {
      final c = await _pump(tester, size: _landscape);
      c.setSize(5);
      await tester.pumpAndSettle();
      final heights = <int, double>{};
      for (final n in [1, 3]) {
        await _select(tester, c, n);
        heights[n] = _details(tester).height;
        expect(heights[n], greaterThan(_square(tester).height), reason: '$n');
      }
      final [short, tall] = [1, 3]
        ..sort((a, b) => heights[a]!.compareTo(heights[b]!));
      // From the taller panel, so the shrink would clamp the offset.
      await _select(tester, c, tall);
      _page(tester).jumpTo(_page(tester).maxScrollExtent);
      await tester.pump();
      await tapStill(tester, tall, short, viewHeight: 834);
    });

    testWidgets('midnight with no tap', (tester) async {
      final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
      await pumpSquare(
        tester,
        const SquareScreen(),
        size: const Size(800, 1280),
        overrides: squareOverrides(clock, zone: _zone),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(SquareScreen)),
      ).read(squareStateProvider.notifier);
      c
        ..setSize(9)
        ..setAnchor(anchorAtLocalMidnight(2026, 11, 4, _zone));
      await tester.pumpAndSettle();
      expect(_shown(tester), 6);
      final before = _details(tester).height;
      final top = _square(tester).top;
      clock.now = DateTime.utc(2026, 11, 10, 12);
      await tester.pump(const Duration(minutes: 1));
      expect(_shown(tester), 7);
      expect(_details(tester).height, isNot(before));
      expect(_square(tester).top, closeTo(top, 0.001));
    });

    testWidgets('a new today does not scroll the page while the square is '
        'below the view', (tester) async {
      final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
      tester.view.padding = const FakeViewPadding(top: 64);
      await pumpSquare(
        tester,
        const SquareScreen(),
        size: _phone,
        overrides: squareOverrides(clock, zone: _zone),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(SquareScreen)),
      ).read(squareStateProvider.notifier);
      c
        ..setSize(9)
        ..setAnchor(anchorAtLocalMidnight(2026, 11, 4, _zone));
      await tester.pumpAndSettle();
      expect(_square(tester).top, greaterThan(844));
      final controls = _controls(tester).top;
      final heights = <double>{_details(tester).height};
      for (var day = 10; day <= 14; day++) {
        clock.now = DateTime.utc(2026, 11, day, 12);
        await tester.pump(const Duration(minutes: 1));
        heights.add(_details(tester).height);
        expect(_controls(tester).top, controls, reason: '$day');
        expect(_page(tester).pixels, 0, reason: '$day');
      }
      expect(heights.length, greaterThan(1));
    });

    testWidgets('"Anchor to today" stays put when it starts from held space', (
      tester,
    ) async {
      final c = await _pump(tester, size: const Size(800, 1280));
      c.setSize(9);
      await tester.pumpAndSettle();
      final heights = <int, double>{};
      for (final n in [1, 7]) {
        await _select(tester, c, n);
        heights[n] = _details(tester).height;
      }
      final [small, tall] = [1, 7]
        ..sort((a, b) => heights[a]!.compareTo(heights[b]!));
      // Back to the top, on the taller panel, as a new square.
      await _select(tester, c, tall);
      for (final side in [11, 9]) {
        c.setSize(side);
        await tester.pumpAndSettle();
      }
      _page(tester).jumpTo(0);
      await tester.pump();
      await _select(tester, c, small);
      expect(
        _square(tester).top - _details(tester).bottom,
        greaterThan(20),
        reason: 'held space',
      );
      final button = find.text('Anchor to today');
      final at = tester.getTopLeft(button);
      await tester.tap(button);
      await tester.pump();
      expect(tester.getTopLeft(button), at);

      // A new square takes the panel's own height.
      expect(_square(tester).top - _details(tester).bottom, 20);
    });

    testWidgets("a new mode, size or width takes the panel's own height", (
      tester,
    ) async {
      final c = await _pump(tester, size: const Size(800, 1280));
      c.setSize(9);
      await tester.pumpAndSettle();
      final heights = <int, double>{};
      for (final n in [1, 7]) {
        await _select(tester, c, n);
        heights[n] = _details(tester).height;
      }
      final [small, tall] = [1, 7]
        ..sort((a, b) => heights[a]!.compareTo(heights[b]!));
      double gap() => _square(tester).top - _details(tester).bottom;
      for (final change in [
        () => c.setMode(SquareMode.numbers),
        () => c.setSize(11),
        () => tester.view.physicalSize = const Size(820, 1280),
      ]) {
        // Held space: a shrink at the top of the page.
        await _select(tester, c, tall);
        _page(tester).jumpTo(0);
        await tester.pump();
        await _select(tester, c, small);
        if (gap() == 20) {
          await _select(tester, c, tall);
          _page(tester).jumpTo(0);
          await tester.pump();
          await _select(tester, c, small);
        }
        expect(gap(), greaterThan(20), reason: "held space");
        change();
        await tester.pumpAndSettle();
        expect(gap(), 20);
      }
    });

    testWidgets('the sideways offset is kept', (tester) async {
      final c = await _pump(tester, size: _phone);
      c.setSize(17);
      await tester.pumpAndSettle();
      await squareAt(tester, 200);
      _sideways(tester).jumpTo(100);
      await tester.pump();
      final at = _sideways(tester).pixels;
      await tester.tapAt(Offset(195, _cell(tester, 1).center.dy));
      await tester.pump();
      expect(_sideways(tester).pixels, at);
    });
  });

  group('the legend', () {
    const ids = ['axis', 'diagonal', 'eighth', 'center', 'today', 'selected'];
    Finder part(String id) => find.byKey(ValueKey('square-legend-$id'));

    testWidgets('is inside the square panel, below the square', (tester) async {
      for (final size in [_desktop, _portrait, _phone]) {
        await _pump(tester, size: size);
        final panel = _square(tester);
        final square = tester.getRect(find.byType(SquareScroller));
        for (final id in [...ids, 'rule']) {
          final rect = tester.getRect(part(id));
          expect(rect.top, greaterThanOrEqualTo(square.bottom), reason: id);
          expect(rect.bottom, lessThanOrEqualTo(panel.bottom), reason: id);
          expect(rect.left, greaterThanOrEqualTo(panel.left), reason: id);
          expect(rect.right, lessThanOrEqualTo(panel.right), reason: id);
        }
      }
    });

    testWidgets('shows all six in every mode', (tester) async {
      final c = await _pump(tester, size: _desktop);
      for (final mode in SquareMode.values) {
        c.setMode(mode);
        await tester.pumpAndSettle();
        for (final id in ids) {
          expect(part(id), findsOneWidget, reason: '$mode $id');
        }
      }
    });

    testWidgets('is right to left in Hebrew', (tester) async {
      await _pump(tester, size: _desktop, locale: _he);
      expect(
        tester.getRect(part('axis')).left,
        greaterThan(tester.getRect(part('diagonal')).left),
      );
    });
  });
}
