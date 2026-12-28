// ZOD-ABT-007: AboutLicensesPanel, the kit's "Open-source licenses" panel
// (about.html lines 20 and 78 to 79): a head over a wrapping row of neutral
// tags, each `Name · LICENSE`, left to right in both languages, and one
// Swiss Ephemeris attribution sentence.
import 'package:astro_mobile/src/about/about_licenses_panel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  double width, {
  String lang = 'en',
  bool light = false,
  double textScale = 1,
}) => pumpAt(
  tester,
  const Padding(padding: EdgeInsets.all(16), child: AboutLicensesPanel()),
  width: width,
  height: 1400,
  locale: Locale(lang),
  light: light,
  textScale: textScale,
);

// The 23 tags, written out here (not imported from the list): the baseline of
// the kit in its order, then the other declared runtime dependencies, then the
// fonts. Swiss Ephemeris names no AGPL version (FND-015 Q5).
const _chips = [
  'Swiss Ephemeris \u00B7 AGPL',
  'astronomy-engine \u00B7 MIT',
  'Flutter \u00B7 BSD-3-Clause',
  'Riverpod \u00B7 MIT',
  'go_router \u00B7 BSD-3-Clause',
  'drift \u00B7 MIT',
  'sqlite3 \u00B7 MIT',
  'shared_preferences \u00B7 BSD-3-Clause',
  'path_provider \u00B7 BSD-3-Clause',
  'intl \u00B7 BSD-3-Clause',
  'material_ui \u00B7 BSD-3-Clause',
  'share_plus \u00B7 BSD-3-Clause',
  'file_picker \u00B7 MIT',
  'flutter_timezone \u00B7 Apache-2.0',
  'archive \u00B7 MIT',
  'ffi \u00B7 BSD-3-Clause',
  'logging \u00B7 BSD-3-Clause',
  'meta \u00B7 BSD-3-Clause',
  'IBM Plex Sans \u00B7 OFL-1.1',
  'IBM Plex Sans Hebrew \u00B7 OFL-1.1',
  'Noto Sans \u00B7 OFL-1.1',
  'Noto Sans Symbols \u00B7 OFL-1.1',
  'Noto Sans Symbols 2 \u00B7 OFL-1.1',
];

Finder _tags() => find.descendant(
  of: find.byKey(const ValueKey('licenses-chips')),
  matching: find.byType(ZodiannTag),
);
Finder _tag(String label) => find.byWidgetPredicate(
  (w) => w is ZodiannTag && w.label == label,
  description: 'tag "$label"',
);

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('shows the title, the 23 tags in order and the Swiss sentence', (
    tester,
  ) async {
    await _pump(tester, 1440);
    expect(find.text('Open-source licenses'), findsOneWidget);
    final shown = tester
        .widgetList<ZodiannTag>(_tags())
        .map((t) => t.label)
        .toList();
    expect(shown, _chips);
    final l = ZodiannLocalizations.of(
      tester.element(find.byType(AboutLicensesPanel)),
    );
    expect(find.text(l.aboutLicensesSwissNote), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every tag is neutral and sits under a left-to-right scope, in '
      'both languages', (tester) async {
    for (final lang in ['en', 'he']) {
      await _pump(tester, 1440, lang: lang);
      for (final t in tester.widgetList<ZodiannTag>(_tags())) {
        expect(t.variant, ZodiannTagVariant.neutral, reason: t.label);
      }
      for (final label in _chips) {
        expect(
          Directionality.of(tester.element(_tag(label))),
          TextDirection.ltr,
          reason: '$lang $label',
        );
      }
    }
  });

  testWidgets('the Hebrew build translates the head and the sentence only', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(find.text('רישיונות קוד פתוח'), findsOneWidget);
    expect(find.textContaining('קוד המקור'), findsOneWidget);
    expect(
      tester.widgetList<ZodiannTag>(_tags()).map((t) => t.label).toList(),
      _chips,
    );
    expect(
      Directionality.of(tester.element(find.text('רישיונות קוד פתוח'))),
      TextDirection.rtl,
    );
  });

  testWidgets('the Hebrew sentence isolates its three Latin runs; English '
      'adds no marks', (tester) async {
    await _pump(tester, 390, lang: 'he');
    final he = ZodiannLocalizations.of(
      tester.element(find.byType(AboutLicensesPanel)),
    ).aboutLicensesSwissNote;
    const runs = [
      'Swiss Ephemeris',
      'GNU Affero General Public License',
      'github.com/yoadazani/zodiann',
    ];
    var expected = he;
    for (final r in runs) {
      expect(
        he,
        contains(r),
        reason: 'the panel isolates $r, the ARB must hold it',
      );
      expected = expected.replaceFirst(r, '\u2066$r\u2069');
    }
    expect(find.text(expected), findsOneWidget);
    expect(find.text(he), findsNothing);

    await _pump(tester, 390);
    final en = ZodiannLocalizations.of(
      tester.element(find.byType(AboutLicensesPanel)),
    ).aboutLicensesSwissNote;
    expect(find.text(en), findsOneWidget);
    expect(en, isNot(contains('\u2066')));
  });

  testWidgets('the row starts at the leading edge: left in English, right in '
      'Hebrew', (tester) async {
    await _pump(tester, 1440);
    final panelEn = tester.getRect(find.byType(AboutLicensesPanel));
    final firstEn = tester.getRect(_tag(_chips.first));
    expect(
      firstEn.left - panelEn.left,
      lessThan(panelEn.right - firstEn.right),
    );

    await _pump(tester, 1440, lang: 'he');
    final panelHe = tester.getRect(find.byType(AboutLicensesPanel));
    final firstHe = tester.getRect(_tag(_chips.first));
    expect(
      panelHe.right - firstHe.right,
      lessThan(firstHe.left - panelHe.left),
    );
  });

  testWidgets('the tags wrap with the kit gap and padding and never overflow', (
    tester,
  ) async {
    for (final (w, scale) in [
      (1440.0, 1.0),
      (834.0, 1.0),
      (390.0, 1.0),
      (390.0, 2.0),
    ]) {
      await _pump(tester, w, textScale: scale);
      expect(tester.takeException(), isNull, reason: '$w x$scale');
      final wrap = tester.widget<Wrap>(
        find.byKey(const ValueKey('licenses-chips')),
      );
      expect(wrap.spacing, ZodiannSpace.s2);
      expect(wrap.runSpacing, ZodiannSpace.s2);
      final panel = tester.getRect(find.byType(AboutLicensesPanel));
      // Body padding s5 (the kit's `.lic { padding: var(--s5) }`).
      final chips = tester.getRect(
        find.byKey(const ValueKey('licenses-chips')),
      );
      expect(chips.left - panel.left, closeTo(ZodiannSpace.s5 + 1, 1.5));
      // Every tag is inside the panel, and none is cut off.
      for (final t in tester.widgetList<ZodiannTag>(_tags())) {
        final r = tester.getRect(_tag(t.label));
        expect(r.left, greaterThanOrEqualTo(panel.left), reason: t.label);
        expect(r.right, lessThanOrEqualTo(panel.right), reason: t.label);
      }
      // 23 tags need more than one row at 390.
      if (w == 390) {
        final tops = {
          for (final t in tester.widgetList<ZodiannTag>(_tags()))
            tester.getRect(_tag(t.label)).top.round(),
        };
        expect(tops.length, greaterThan(3), reason: 'wrapped at $w');
      }
    }
  });

  testWidgets('the title is a header, each tag is announced by its text, the '
      'sentence is plain text', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 1440);
    final title = tester.getSemantics(find.text('Open-source licenses'));
    expect(title.getSemanticsData().flagsCollection.isHeader, isTrue);
    for (final label in _chips) {
      final s = tester.getSemantics(_tag(label));
      expect(s.label, label);
      expect(
        s.getSemanticsData().flagsCollection.isButton,
        isFalse,
        reason: label,
      );
      expect(s.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    }
    final l = ZodiannLocalizations.of(
      tester.element(find.byType(AboutLicensesPanel)),
    );
    final note = tester.getSemantics(find.text(l.aboutLicensesSwissNote));
    expect(note.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('nothing in the panel is tappable', (tester) async {
    await _pump(tester, 1440);
    expect(
      find.descendant(
        of: find.byType(AboutLicensesPanel),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(AboutLicensesPanel),
        matching: find.byType(GestureDetector),
      ),
      findsNothing,
    );
  });
}
