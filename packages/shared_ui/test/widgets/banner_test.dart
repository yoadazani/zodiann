// ZOD-UI-012: ZodiannBanner structure: the two variants' colours, the
// kit.css `.banner` geometry, wrapping at a narrow width and a large text
// scale, RTL, semantics and live theme switching.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

const _message = 'The anchor is after today.';
const _long =
    'Today is more than 3,721 cells from the anchor. The square stopped at '
    'the largest size, 61 × 61. This sentence is long enough to wrap.';

final _themes = {
  'Graphite': ZodiannTheme.graphite,
  'Porcelain': ZodiannTheme.porcelain,
};

Finder _banner() => find.byType(ZodiannBanner);

Finder _box() =>
    find.descendant(of: _banner(), matching: find.byType(DecoratedBox)).first;

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<DecoratedBox>(_box()).decoration as BoxDecoration;

Widget _wide(ZodiannBannerVariant v, {String message = _message}) => SizedBox(
  width: 400,
  child: ZodiannBanner(variant: v, icon: ZodiannIcons.info, message: message),
);

void main() {
  setUpAll(loadBundledFonts);

  group('colours', () {
    for (final entry in _themes.entries) {
      testWidgets(
        'neutral: accent-soft fill, accent-line border, accent-strong '
        'icon: ${entry.key}',
        (tester) async {
          await pumpInApp(
            tester,
            _wide(ZodiannBannerVariant.neutral),
            theme: entry.value,
          );
          final s = entry.value.extension<ZodiannSurfaces>()!;
          final d = _decoration(tester);
          expect(d.color, s.accentSoft);
          final border = d.border! as Border;
          expect(border.top.color, s.accentLine);
          expect(border.top.width, ZodiannSize.hairline);
          final icon = tester.widget<ZodiannIcon>(
            find.descendant(of: _banner(), matching: find.byType(ZodiannIcon)),
          );
          expect(icon.color, s.accentStrong);
        },
      );

      testWidgets(
        'danger: danger-soft fill, danger border at 40 %, accent-strong '
        'icon: ${entry.key}',
        (tester) async {
          await pumpInApp(
            tester,
            _wide(ZodiannBannerVariant.danger),
            theme: entry.value,
          );
          final s = entry.value.extension<ZodiannSurfaces>()!;
          final d = _decoration(tester);
          expect(d.color, s.dangerSoft);
          final border = d.border! as Border;
          expect(
            border.top.color,
            s.danger.withValues(alpha: ZodiannStates.bannerDangerBorderOpacity),
          );
          expect(ZodiannStates.bannerDangerBorderOpacity, 0.4);
          final icon = tester.widget<ZodiannIcon>(
            find.descendant(of: _banner(), matching: find.byType(ZodiannIcon)),
          );
          expect(icon.color, s.accentStrong);
        },
      );

      testWidgets('the message is in text colour, small style: ${entry.key}', (
        tester,
      ) async {
        await pumpInApp(
          tester,
          _wide(ZodiannBannerVariant.neutral),
          theme: entry.value,
        );
        final s = entry.value.extension<ZodiannSurfaces>()!;
        final styles = entry.value.extension<ZodiannTextStyles>()!;
        final text = tester.widget<Text>(
          find.descendant(of: _banner(), matching: find.text(_message)),
        );
        expect(text.style!.fontSize, styles.small.fontSize);
        expect(text.style!.fontSize, 13);
        expect(text.style!.color, s.text);
      });
    }
  });

  group('geometry', () {
    testWidgets('radius md, padding 12 / 16, icon 16 with a 12 gap', (
      tester,
    ) async {
      await pumpInApp(tester, _wide(ZodiannBannerVariant.neutral));
      expect(_decoration(tester).borderRadius, ZodiannRadius.control);
      final box = tester.getRect(_box());
      final icon = tester.getRect(
        find.descendant(of: _banner(), matching: find.byType(ZodiannIcon)),
      );
      final text = tester.getRect(find.text(_message));
      expect(icon.width, ZodiannSize.iconSmall);
      expect(icon.height, ZodiannSize.iconSmall);
      // The 1 px border sits inside the box, then the 16 padding.
      expect(
        icon.left,
        closeTo(box.left + ZodiannSize.hairline + ZodiannSpace.s4, 0.01),
      );
      expect(
        text.left,
        closeTo(icon.right + ZodiannSpace.s3, 0.01),
        reason: '12 between the icon and the text',
      );
      expect(
        icon.top,
        closeTo(
          box.top +
              ZodiannSize.hairline +
              ZodiannSpace.s3 +
              ZodiannSize.bannerIconNudge,
          0.01,
        ),
        reason: 'the icon sits 1 px down',
      );
      expect(
        text.top,
        closeTo(box.top + ZodiannSize.hairline + ZodiannSpace.s3, 2),
      );
    });

    testWidgets('takes its parent width', (tester) async {
      await pumpInApp(tester, _wide(ZodiannBannerVariant.neutral));
      expect(tester.getSize(_banner()).width, 400);
    });
  });

  group('wrapping', () {
    testWidgets('a long message wraps at 320 dp and text scale 2.0 without '
        'overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ZodiannTheme.graphite,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 800),
              textScaler: TextScaler.linear(2),
            ),
            child: Material(
              child: Align(
                alignment: Alignment.topCenter,
                child: ZodiannBanner(
                  variant: ZodiannBannerVariant.neutral,
                  icon: ZodiannIcons.alert,
                  message: _long,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final size = tester.getSize(_banner());
      expect(size.width, 320);
      expect(size.height, greaterThan(100), reason: 'several lines');
    });
  });

  group('RTL', () {
    testWidgets('the icon is on the right (the start side) in Hebrew', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        _wide(ZodiannBannerVariant.neutral),
        hebrew: true,
      );
      final icon = tester.getRect(
        find.descendant(of: _banner(), matching: find.byType(ZodiannIcon)),
      );
      final text = tester.getRect(find.text(_message));
      expect(icon.left, greaterThan(text.left));
      expect(
        tester.getRect(_box()).right - icon.right,
        closeTo(ZodiannSize.hairline + ZodiannSpace.s4, 0.01),
      );
    });
  });

  group('semantics', () {
    testWidgets('one live-region node named by the message; the icon is '
        'excluded', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpInApp(tester, _wide(ZodiannBannerVariant.danger));
      final node = tester.getSemantics(_banner());
      final data = node.getSemanticsData();
      expect(data.label, _message);
      expect(data.flagsCollection.isLiveRegion, isTrue);
      var children = 0;
      node.visitChildren((_) {
        children++;
        return true;
      });
      expect(children, 0);
      handle.dispose();
    });
  });

  group('live theme switch', () {
    testWidgets('colours follow the theme', (tester) async {
      await pumpInApp(
        tester,
        _wide(ZodiannBannerVariant.neutral),
        theme: ZodiannTheme.graphite,
      );
      final graphite = _decoration(tester).color;
      await pumpInApp(
        tester,
        _wide(ZodiannBannerVariant.neutral),
        theme: ZodiannTheme.porcelain,
      );
      await tester.pumpAndSettle();
      expect(_decoration(tester).color, isNot(graphite));
    });
  });
}
