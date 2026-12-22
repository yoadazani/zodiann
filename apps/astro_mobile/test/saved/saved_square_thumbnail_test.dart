// ZOD-DAT-001: the saved square's thumbnail pattern and painter.
import 'package:astro_mobile/src/saved/saved_square_thumbnail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_ui/shared_ui.dart';

const _p = ThumbnailCell.plain;
const _a = ThumbnailCell.axis;
const _d = ThumbnailCell.diagonal;
const _c = ThumbnailCell.center;

int _count(List<ThumbnailCell> cells, ThumbnailCell kind) =>
    cells.where((c) => c == kind).length;

void main() {
  group('thumbnailCells', () {
    test('size 3 is the literal pattern, row-major', () {
      expect(thumbnailCells(3, defaultHighlightRules), [
        _d, _a, _d, //
        _a, _c, _a,
        _d, _a, _d,
      ]);
    });

    test('size 5 has 8 axis and 8 diagonal cells and one center', () {
      final cells = thumbnailCells(5, defaultHighlightRules);
      expect(cells, hasLength(25));
      expect(_count(cells, _a), 8);
      expect(_count(cells, _d), 8);
      expect(_count(cells, _c), 1);
      expect(cells[12], _c);
      // The row and the column through the center are the axes.
      for (var i = 0; i < 5; i++) {
        if (i != 2) {
          expect(cells[2 * 5 + i], _a, reason: 'row, column $i');
          expect(cells[i * 5 + 2], _a, reason: 'column, row $i');
        }
      }
    });

    test('size 9 has 16 axis cells and a center in the middle', () {
      final cells = thumbnailCells(9, defaultHighlightRules);
      expect(cells, hasLength(81));
      expect(_count(cells, _a), 16);
      expect(cells[40], _c);
    });

    test('a side is capped at 13 cells: size 43 equals size 13', () {
      final big = thumbnailCells(43, defaultHighlightRules);
      expect(big, hasLength(169));
      expect(big, thumbnailCells(13, defaultHighlightRules));
    });

    test('every cell agrees with the classifier (cross-check)', () {
      final cells = thumbnailCells(13, defaultHighlightRules);
      for (var row = 0; row < 13; row++) {
        for (var col = 0; col < 13; col++) {
          final cell = spiralCell(spiralNumberAt(col - 6, row - 6));
          final expected = switch (classifyHighlight(cell)) {
            HighlightCategory.axis => _a,
            HighlightCategory.diagonal => _d,
            HighlightCategory.eighth => ThumbnailCell.eighth,
            null => cell.isCenter ? _c : _p,
          };
          expect(cells[row * 13 + col], expected, reason: '$col,$row');
        }
      }
    });

    test('a category with no rule is not coloured', () {
      final rules = [
        for (final r in defaultHighlightRules)
          if (r.id != HighlightCategory.eighth.defaultRuleId) r,
      ];
      expect(thumbnailCells(13, rules).contains(ThumbnailCell.eighth), isFalse);
      final none = thumbnailCells(13, const []);
      expect(_count(none, _c), 1);
      expect(_count(none, _p), 168);
    });
  });

  group('SavedSquareThumbnail', () {
    Future<void> pump(WidgetTester tester, TextDirection dir, int size) =>
        tester.pumpWidget(
          MaterialApp(
            theme: ZodiannTheme.graphite,
            home: Directionality(
              textDirection: dir,
              child: Center(
                child: SavedSquareThumbnail(
                  size: size,
                  highlights: defaultHighlightRules,
                ),
              ),
            ),
          ),
        );

    ThumbnailPainter painter(WidgetTester tester) => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(SavedSquareThumbnail),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((p) => p.painter)
        .whereType<ThumbnailPainter>()
        .single;

    testWidgets('is 52 by 52 and never mirrors', (tester) async {
      await pump(tester, TextDirection.ltr, 9);
      expect(
        tester.getSize(find.byType(SavedSquareThumbnail)),
        const Size(52, 52),
      );
      final ltr = painter(tester).cells;
      await pump(tester, TextDirection.rtl, 9);
      expect(
        tester.getSize(find.byType(SavedSquareThumbnail)),
        const Size(52, 52),
      );
      expect(painter(tester).cells, ltr);
    });

    testWidgets('adds no semantics', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, TextDirection.ltr, 9);
      expect(
        tester.getSemantics(find.byType(SavedSquareThumbnail)).label,
        isEmpty,
      );
      handle.dispose();
    });
  });
}
