// ZOD-L10-004 (L-5, MASTER §13): every screen's Hebrew layout is the mirror of
// its English one. The probes are direction-sensitive children, not the
// full-width containers, which are symmetric about the centre and prove nothing.
// Canvases and the L-7 pinned values are probed `unchanged`.
import 'package:astro_mobile/src/about/about_hero.dart';
import 'package:astro_mobile/src/about/about_note.dart';
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/saved/saved_square_thumbnail.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/settings/settings_panel.dart';
import 'package:astro_mobile/src/settings/settings_row.dart';
import 'package:astro_mobile/src/settings/settings_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/mirror_probe.dart';
import '../saved/fake_square_store.dart';
import '../support/page_harness.dart';

void main() {
  setUpAll(loadPlexFonts);

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets('settings at $width mirrors', (tester) async {
      await expectMirrored(
        tester,
        width: width,
        pump: (locale) => pumpAt(
          tester,
          const SettingsScreen(),
          width: width,
          height: 2400,
          locale: locale,
          scroll: false,
        ),
        probes: {
          'first panel': Probe(find.byType(SettingsPanel).at(0), Mirror.exact),
          'second panel': Probe(find.byType(SettingsPanel).at(1), Mirror.exact),
          'first row label': Probe(
            find.byKey(const ValueKey('settings-row-label')),
            Mirror.start,
          ),
          'first row': Probe(find.byType(SettingsRow), Mirror.exact),
        },
      );
    });
  }

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets('about at $width mirrors', (tester) async {
      await expectMirrored(
        tester,
        width: width,
        pump: (locale) => pumpAt(
          tester,
          const AboutScreen(),
          width: width,
          height: 2400,
          locale: locale,
          scroll: false,
        ),
        probes: {
          'page': Probe(find.byKey(const ValueKey('about-page')), Mirror.exact),
          // Direction-sensitive: where the text starts.
          'hero text': Probe(
            find.descendant(
              of: find.byType(AboutHero),
              matching: find.byType(Text),
            ),
            Mirror.start,
          ),
          'first note': Probe(find.byType(AboutNote), Mirror.start),
        },
      );
    });
  }

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets('saved squares at $width mirrors', (tester) async {
      await expectMirrored(
        tester,
        width: width,
        pump: (locale) async {
          await pumpAt(
            tester,
            const SavedSquaresScreen(),
            width: width,
            height: 2400,
            locale: locale,
            scroll: false,
            overrides: [
              squareStoreProvider.overrideWithValue(
                FakeSquareStore([
                  fakeSquare('A', mode: SquareMode.numbers),
                  fakeSquare('B', mode: SquareMode.dates, day: 2),
                ]),
              ),
              squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
            ],
          );
          await tester.pumpAndSettle();
        },
        probes: {
          'first row': Probe(find.byType(SavedSquareRow), Mirror.exact),
          'thumbnail': Probe(find.byType(SavedSquareThumbnail), Mirror.start),
          'row name': Probe(
            find.descendant(
              of: find.byType(SavedSquareRow),
              // The Hebrew row wraps a name in an isolate (ZOD-L10-006).
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Text && (w.data == 'A' || w.data == '\u2068A\u2069'),
              ),
            ),
            Mirror.start,
          ),
        },
      );
    });
  }
}
