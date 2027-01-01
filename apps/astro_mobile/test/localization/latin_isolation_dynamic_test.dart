// ZOD-L10-006 (L-7, plan D2, D7): saved names, and a date-time that never wraps.
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../saved/fake_square_store.dart';
import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

const _fsi = '\u2068';
const _pdi = '\u2069';

List<String> _drawn(WidgetTester tester) {
  final out = <String>[];
  void walk(RenderObject o) {
    if (o is RenderParagraph) {
      out.add(o.text.toPlainText(includeSemanticsLabels: false));
    }
    o.visitChildren(walk);
  }

  walk(tester.binding.renderViews.first);
  return out;
}

void main() {
  setUpAll(loadPlexFonts);

  Future<void> pumpSaved(WidgetTester tester, String locale) async {
    await pumpAt(
      tester,
      const SavedSquaresScreen(),
      width: 1440,
      height: 2400,
      locale: Locale(locale),
      scroll: false,
      overrides: [
        squareStoreProvider.overrideWithValue(
          FakeSquareStore([
            fakeSquare('Gann 2026', mode: SquareMode.numbers, size: 17),
            fakeSquare('ריבוע שלי', mode: SquareMode.dates, day: 2),
            fakeSquare('Gann 2026 ריבוע', mode: SquareMode.datetime, day: 21),
          ]),
        ),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Hebrew: a name of either direction, or both, is one '
      'first-strong isolate, never forced', (tester) async {
    await pumpSaved(tester, 'he');
    final drawn = _drawn(tester);
    for (final name in ['Gann 2026', 'ריבוע שלי', 'Gann 2026 ריבוע']) {
      expect(drawn, contains('$_fsi$name$_pdi'), reason: name);
    }
    // FSI, never LRI or RLI, around a name.
    expect(drawn.join().contains('\u2067'), isFalse);
  });

  testWidgets('English: a name is drawn as written', (tester) async {
    await pumpSaved(tester, 'en');
    expect(_drawn(tester), contains('Gann 2026'));
    expect(
      _drawn(tester),
      isNot(
        contains(
          '$_fsi'
          'Gann 2026$_pdi',
        ),
      ),
    );
  });

  testWidgets('Hebrew: the anchor date-time is one unit with no ordinary '
      'space', (tester) async {
    await pumpSaved(tester, 'he');
    final anchors = _drawn(tester).where((t) => t.startsWith('עוגן '));
    expect(anchors, isNotEmpty);
    for (final a in anchors) {
      expect(a, matches(RegExp('^עוגן \u2066[^ ]+\u2069\$')), reason: a);
    }
  });

  // D7: a date-time in a narrow Hebrew line stays on one line.
  Future<(double, double)> tops(WidgetTester tester, String sentence) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 260,
              child: Text(sentence, style: const TextStyle(fontSize: 14)),
            ),
          ),
        ),
      ),
    );
    final p = tester.renderObject<RenderParagraph>(find.byType(RichText).first);
    final text = p.text.toPlainText(includeSemanticsLabels: false);
    double topOf(String needle) => p
        .getBoxesForSelection(
          TextSelection(
            baseOffset: text.indexOf(needle),
            extentOffset: text.indexOf(needle) + needle.length,
          ),
        )
        .first
        .top;
    return (topOf('12.8.2026'), topOf('00:00'));
  }

  testWidgets('a date-time beside a long Hebrew sentence stays on one line at '
      'a narrow width; an ordinary space would wrap it (D7)', (tester) async {
    const sentence = 'העוגן';
    final (dateTop, timeTop) = await tops(
      tester,
      '$sentence ${const DateFormatRule(hebrew: true).shown('12.8.2026 00:00')}',
    );
    expect(timeTop, dateTop);
    final (d2, t2) = await tops(
      tester,
      '$sentence \u206612.8.2026 00:00\u2069',
    );
    expect(t2, greaterThan(d2), reason: 'control: the plain space wraps');
  });
}
