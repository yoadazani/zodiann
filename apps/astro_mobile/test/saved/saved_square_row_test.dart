// ZOD-DAT-001: a saved square's row.
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/saved/saved_square_thumbnail.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/page_harness.dart';

SquareConfig _square({
  String name = 'Eclipse window',
  SquareMode mode = SquareMode.datetime,
  int size = 13,
}) => SquareConfig(
  id: 'a',
  name: name,
  mode: mode,
  anchor: mode == SquareMode.numbers
      ? null
      : OffsetDateTime(DateTime.utc(2026, 8, 11, 21), 180),
  size: size,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026, 11, 9, 23, 30),
);

Future<void> _pump(
  WidgetTester tester,
  SquareConfig square, {
  double width = 1200,
  bool compact = false,
  Locale locale = const Locale('en'),
  double textScale = 1,
  VoidCallback? onOpen,
  VoidCallback? onRename,
  VoidCallback? onDelete,
  int zone = 0,
}) => pumpAt(
  tester,
  SavedSquareRow(
    square: square,
    compact: compact,
    onOpen: onOpen,
    onRename: onRename,
    onDelete: onDelete,
  ),
  width: width,
  locale: locale,
  textScale: textScale,
  overrides: [
    squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(zone)),
  ],
);

bool _enabled(WidgetTester tester, Finder f) {
  final w = tester.widget(f);
  if (w is ZodiannButton) return w.onPressed != null;
  if (w is ZodiannIconButton) return w.onPressed != null;
  throw StateError('not a button');
}

Finder _iconButton(String label) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == label,
);

void main() {
  testWidgets('a wide row shows the name, tag, meta, date and actions', (
    tester,
  ) async {
    await _pump(tester, _square());
    expect(find.text('Eclipse window'), findsOneWidget);
    expect(find.byType(SavedSquareThumbnail), findsOneWidget);
    final tag = tester.widget<ZodiannTag>(find.byType(ZodiannTag));
    expect(tag.label, 'Date and time');
    expect(tag.variant, ZodiannTagVariant.neutral);
    expect(find.text('13×13'), findsOneWidget);
    expect(find.text('Anchor 12/08/2026 00:00'), findsOneWidget);
    expect(find.text('Updated'), findsOneWidget);
    expect(find.text('9.11.26'), findsOneWidget);
    expect(find.widgetWithText(ZodiannButton, 'Open'), findsOneWidget);
    expect(_iconButton('Rename Eclipse window'), findsOneWidget);
    expect(_iconButton('Delete Eclipse window'), findsOneWidget);
  });

  testWidgets('numbers mode has no anchor', (tester) async {
    await _pump(tester, _square(mode: SquareMode.numbers, size: 9));
    expect(find.textContaining('Anchor'), findsNothing);
    expect(find.text('Numbers'), findsOneWidget);
  });

  testWidgets('sizes outside the presets are Custom', (tester) async {
    await _pump(tester, _square(size: 25));
    expect(find.text('25×25 (Custom)'), findsOneWidget);
    await _pump(tester, _square(size: 21));
    expect(find.text('21×21'), findsOneWidget);
  });

  testWidgets('actions are disabled without callbacks', (tester) async {
    await _pump(tester, _square());
    expect(_enabled(tester, find.byType(ZodiannButton)), isFalse);
    expect(_enabled(tester, _iconButton('Rename Eclipse window')), isFalse);
    expect(_enabled(tester, _iconButton('Delete Eclipse window')), isFalse);
  });

  testWidgets('actions call their callbacks once', (tester) async {
    var open = 0, rename = 0, delete = 0;
    await _pump(
      tester,
      _square(),
      onOpen: () => open++,
      onRename: () => rename++,
      onDelete: () => delete++,
    );
    await tester.tap(find.byType(ZodiannButton));
    await tester.tap(_iconButton('Rename Eclipse window'));
    await tester.tap(_iconButton('Delete Eclipse window'));
    expect([open, rename, delete], [1, 1, 1]);
  });

  testWidgets('compact: one overflow button with a menu', (tester) async {
    var open = 0;
    await _pump(
      tester,
      _square(),
      width: 360,
      compact: true,
      onOpen: () => open++,
    );
    expect(find.byType(ZodiannButton), findsNothing);
    expect(find.text('Updated'), findsNothing);
    final more = _iconButton('More actions for Eclipse window');
    expect(more, findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Rename'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    bool itemEnabled(String text) =>
        tester
            .widget<MenuItemButton>(find.widgetWithText(MenuItemButton, text))
            .onPressed !=
        null;
    expect(itemEnabled('Open'), isTrue);
    expect(itemEnabled('Rename'), isFalse);
    expect(itemEnabled('Delete'), isFalse);
    await tester.tap(find.widgetWithText(MenuItemButton, 'Open'));
    await tester.pumpAndSettle();
    expect(open, 1);
  });

  testWidgets('Hebrew texts and mirrored order, thumbnail stays LTR', (
    tester,
  ) async {
    await _pump(tester, _square(), locale: const Locale('he'));
    // The date and time are one left-to-right unit inside the Hebrew sentence
    // (MASTER §13): isolated, so the time does not move before the date.
    expect(find.text('עוגן \u206612.8.2026\u00A000:00\u2069'), findsOneWidget);
    expect(find.text('עודכן'), findsOneWidget);
    final thumb = tester.getCenter(find.byType(SavedSquareThumbnail)).dx;
    final open = tester.getCenter(find.byType(ZodiannButton)).dx;
    expect(thumb, greaterThan(open), reason: 'thumbnail at the start (right)');
    await _pump(tester, _square(size: 25), locale: const Locale('he'));
    expect(find.text('25×25 (מותאם)'), findsOneWidget);
  });

  testWidgets('Updated follows the injected zone', (tester) async {
    await _pump(tester, _square());
    expect(find.text('9.11.26'), findsOneWidget);
    await _pump(tester, _square(), zone: 120);
    expect(find.text('10.11.26'), findsOneWidget);
  });

  for (final locale in [const Locale('en'), const Locale('he')]) {
    for (final entry in {360.0: true, 600.0: false, 1200.0: false}.entries) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('layout: ${locale.languageCode} ${entry.key} x$scale', (
          tester,
        ) async {
          await _pump(
            tester,
            _square(name: 'א' * 30 + ' b' * 15, size: 25),
            width: entry.key,
            compact: entry.value,
            locale: locale,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final rects = [
            for (final e in [
              ...find.byType(ZodiannButton).evaluate(),
              ...find.byType(ZodiannIconButton).evaluate(),
            ])
              tester.getRect(find.byWidget(e.widget)),
          ]..sort((a, b) => a.left.compareTo(b.left));
          expect(rects, isNotEmpty);
          for (final r in rects) {
            expect(r.height, greaterThanOrEqualTo(minTarget));
            expect(r.width, greaterThanOrEqualTo(minTarget));
          }
          for (var i = 1; i < rects.length; i++) {
            expect(
              rects[i].left - rects[i - 1].right,
              greaterThanOrEqualTo(minTargetGap),
            );
          }
        });
      }
    }
  }

  testWidgets("tablet width: the actions stay at the row end, as when wide", (
    tester,
  ) async {
    Future<double> endGap(double width) async {
      await _pump(tester, _square(), width: width);
      final end = tester.getRect(_iconButton("Delete Eclipse window")).right;
      return width - end;
    }

    expect(
      await endGap(600),
      moreOrLessEquals(await endGap(1200), epsilon: 0.5),
    );
  });

  testWidgets('the rename and delete labels carry the full name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final long = 'n' * 60;
    await _pump(tester, _square(name: long));
    expect(find.bySemanticsLabel('Rename $long'), findsOneWidget);
    expect(find.bySemanticsLabel('Delete $long'), findsOneWidget);
    handle.dispose();
  });
}
