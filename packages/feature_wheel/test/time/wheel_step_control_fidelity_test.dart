// ZOD-WHL-015: the step control against the designer's desktop screens
// (screens/01-zodiac-wheel_desktop_{en,he}_dark.png). The Time panel's body
// is 428 px wide there, from x 967 in English and x 45 in Hebrew; positions
// below are relative to the control's left edge.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/whole_labels.dart';
import '../support/step_harness.dart';

const _tolerance = 3.0;

Finder get _control => find.byType(WheelStepControl);

Finder get _segments => find.byType(ZodiannSegmentedControl<WheelStep>);

Rect _track(WidgetTester tester) => tester.getRect(
  find.descendant(of: _segments, matching: find.byType(DecoratedBox)).first,
);

Rect _text(WidgetTester tester, String label) => tester
    .getRect(find.text(label))
    .shift(Offset(-tester.getRect(_control).left, 0));

Rect _thumb(WidgetTester tester, String label) => tester
    .getRect(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(AnimatedContainer),
      ),
    )
    .shift(Offset(-tester.getRect(_control).left, 0));

Matcher _near(double value) => closeTo(value, _tolerance);

void main() {
  setUpAll(loadWheelMediumFonts);

  testWidgets('the track is the full 428 by 40', (tester) async {
    await pumpStepControl(tester);
    expect(_track(tester).width, 428);
    expect(_track(tester).height, 40);
  });

  testWidgets('English: content-wide segments from the start edge', (
    tester,
  ) async {
    await pumpStepControl(tester);
    final day = _thumb(tester, 'Day');
    expect(day.left, _near(59));
    expect(day.right, _near(106));
    expect(day.height, 32);
    expect(_text(tester, 'Hour').left, _near(16));
    expect(_text(tester, '30 days').right, _near(226));
  });

  testWidgets('Hebrew: content-wide segments from the right edge', (
    tester,
  ) async {
    await pumpStepControl(tester, locale: const Locale('he'));
    final day = _thumb(tester, 'יום');
    expect(day.left, _near(332));
    expect(day.right, _near(372));
    expect(_text(tester, 'שעה').right, _near(412));
    // The app's positions, not the screen's (about 290 and 230): the short
    // "יום" keeps a 44 px slot, which moves what follows it (accepted).
    expect(_text(tester, 'שבוע').left, closeTo(285, 1));
    expect(_text(tester, 'שבוע').right, closeTo(314, 1));
    expect(_text(tester, '30 יום').left, closeTo(225, 1));
    expect(_text(tester, '30 יום').right, closeTo(259, 1));
  });

  for (final (language, label) in const [('en', 'Step'), ('he', 'צעד')]) {
    testWidgets('the label sits 6 above the track at its start, $language', (
      tester,
    ) async {
      await pumpStepControl(tester, locale: Locale(language));
      final text = tester.getRect(find.text(label));
      final track = _track(tester);
      expect(track.top - text.bottom, closeTo(6, 0.5));
      if (language == 'he') {
        expect(text.right, closeTo(track.right, 0.5));
      } else {
        expect(text.left, closeTo(track.left, 0.5));
      }
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('the label is text-2, ${brightness.name}', (tester) async {
      await pumpStepControl(tester, brightness: brightness);
      final theme = brightness == Brightness.dark
          ? ZodiannTheme.graphite
          : ZodiannTheme.porcelain;
      expect(
        tester.widget<Text>(find.text('Step')).style!.color,
        theme.extension<ZodiannSurfaces>()!.text2,
      );
    });
  }

  // ZOD-UI-016: at 320 dp and text scale 2.0 no label of the step control is
  // cut or broken inside a word (a regression pin for ZOD-WHL-015/025; the
  // behavior itself is tested in shared_ui).
  for (final (locale, labels) in const [
    (Locale('en'), ['Hour', 'Day', 'Week', '30 days']),
    (Locale('he'), ['שעה', 'יום', 'שבוע', '30 יום']),
  ]) {
    testWidgets(
      'step control shows every label whole at 320 dp and text scale 2.0 '
      '(${locale.languageCode})',
      (tester) async {
        await pumpStepControl(
          tester,
          screen: 320,
          width: 320,
          locale: locale,
          textScale: 2,
        );
        expectWholeLabels(tester, labels);
      },
    );
  }
}
