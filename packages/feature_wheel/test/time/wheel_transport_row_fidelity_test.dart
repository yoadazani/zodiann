// ZOD-WHL-016: the transport row against the designer's desktop screens
// (screens/01-zodiac-wheel_desktop_{en,he}_dark.png). The Time panel's body
// is 428 px wide there, from x 967 in English and x 45 in Hebrew; positions
// below are relative to the row's top left corner.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/transport_harness.dart';

const _tolerance = 1.0;

Rect _row(WidgetTester tester) =>
    tester.getRect(find.byType(WheelTransportRow));

Rect _box(WidgetTester tester, String label) {
  final button = find.byWidgetPredicate(
    (w) => w is ZodiannIconButton && w.semanticLabel == label,
  );
  return tester
      .getRect(
        find.descendant(of: button, matching: find.byType(DecoratedBox)).first,
      )
      .shift(-_row(tester).topLeft);
}

/// The painted extent of the zone label's lines; the widget itself fills the
/// rest of the row.
Rect _zoneText(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(WheelTimeZoneLabel),
    matching: find.byType(RichText),
  );
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    ),
  );
  return boxes
      .map((b) => b.toRect())
      .reduce((a, b) => a.expandToInclude(b))
      .shift(paragraph.localToGlobal(Offset.zero) - _row(tester).topLeft);
}

void main() {
  setUpAll(loadWheelMediumFonts);

  for (final (language, back, forward, backLeft, forwardLeft, slotLeft)
      in const [
        ('en', 'Back', 'Forward', 0.0, 118.0, 58.0),
        ('he', 'אחורה', 'קדימה', 382.0, 264.0, 322.0),
      ]) {
    testWidgets('the buttons sit where the screen draws them, $language', (
      tester,
    ) async {
      await pumpTransport(tester, locale: Locale(language));
      expect(_row(tester).width, 428);
      expect(_row(tester).height, 48);
      final slot = Rect.fromLTWH(slotLeft, 0, 48, 48);
      for (final (label, left) in [(back, backLeft), (forward, forwardLeft)]) {
        final box = _box(tester, label);
        expect(box.left, closeTo(left, _tolerance), reason: label);
        expect(box.right, closeTo(left + 46, _tolerance), reason: label);
        expect(box.top, closeTo(1, _tolerance), reason: label);
        expect(box.height, 46, reason: label);
        expect(box.overlaps(slot), isFalse, reason: '$label leaves play room');
      }
    });

    testWidgets('the play disc fills its place, $language', (tester) async {
      await pumpTransport(tester, locale: Locale(language));
      final disc = tester
          .getRect(
            find
                .descendant(
                  of: find.byType(ZodiannPlayButton),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .shift(-_row(tester).topLeft);
      expect(disc.left, closeTo(slotLeft, _tolerance));
      expect(disc.top, closeTo(0, _tolerance));
      expect(disc.size, const Size(48, 48));
    });

    testWidgets('the zone label reaches the end edge, $language', (
      tester,
    ) async {
      await pumpTransport(tester, locale: Locale(language));
      final text = _zoneText(tester);
      if (language == 'he') {
        expect(text.left, closeTo(0, _tolerance));
      } else {
        expect(text.right, closeTo(428, _tolerance));
      }
    });
  }
}
