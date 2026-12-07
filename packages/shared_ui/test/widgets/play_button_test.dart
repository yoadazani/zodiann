// ZOD-WHL-017: the play button (MASTER §7.3, kit.css `.play`, `.play.on`): a
// 48 px accent disc that becomes an accent ring with a pause glyph while
// playing, with UI-004's states via ZodiannPressable.
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/icons/zodiann_icon.dart' show ZodiannIconPainter;
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/button_harness.dart';

Finder _in(Finder matching) =>
    find.descendant(of: find.byType(ZodiannPlayButton), matching: matching);

Finder _disc() => _in(find.byType(DecoratedBox)).first;

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<DecoratedBox>(_disc()).decoration as BoxDecoration;

ZodiannIconData _glyph(WidgetTester tester) =>
    tester.widget<ZodiannIcon>(_in(find.byType(ZodiannIcon))).icon;

ZodiannIconPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(ZodiannIcon),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as ZodiannIconPainter;

Widget _button({bool playing = false, VoidCallback? onPressed}) =>
    ZodiannPlayButton(
      playing: playing,
      semanticLabel: 'Play',
      onPressed: onPressed,
    );

void main() {
  for (final (name, theme) in [
    ('graphite', ZodiannTheme.graphite),
    ('porcelain', ZodiannTheme.porcelain),
  ]) {
    final s = theme.extension<ZodiannSurfaces>()!;

    testWidgets('$name idle: an accent disc with the play glyph', (
      tester,
    ) async {
      await pumpInApp(tester, _button(onPressed: () {}), theme: theme);
      expect(tester.getSize(_disc()), const Size.square(48));
      final d = _decoration(tester);
      expect(d.shape, BoxShape.circle);
      expect(d.color, s.accent);
      expect(d.border, isNull);
      expect(_glyph(tester), ZodiannIcons.play);
      expect(_painter(tester).size, ZodiannSize.icon);
      expect(_painter(tester).color, s.onAccent);
      expect(
        tester.getCenter(_in(find.byType(ZodiannIcon))),
        tester.getCenter(_disc()),
      );
    });

    testWidgets('$name playing: an accent ring with the pause glyph', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        _button(playing: true, onPressed: () {}),
        theme: theme,
      );
      expect(tester.getSize(_disc()), const Size.square(48));
      final d = _decoration(tester);
      expect(d.shape, BoxShape.circle);
      expect(d.color, isNull);
      expect(
        d.border,
        Border.all(color: s.accent, width: ZodiannSize.playRing),
      );
      expect(_glyph(tester), ZodiannIcons.pause);
      expect(_painter(tester).color, s.accentStrong);
    });
  }

  testWidgets('a tap, Enter and Space each press once', (tester) async {
    var presses = 0;
    await pumpInApp(tester, _button(onPressed: () => presses++));
    await tester.tap(find.byType(ZodiannPlayButton));
    expect(presses, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(presses, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(presses, 3);
  });

  testWidgets('a named button with no toggle state', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpInApp(tester, _button(playing: true, onPressed: () {}));
    expect(
      tester.getSemantics(find.byType(ZodiannPlayButton)),
      matchesSemantics(
        label: 'Play',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('disabled when onPressed is null', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpInApp(tester, _button());
    expect(
      tester.getSemantics(find.byType(ZodiannPlayButton)),
      matchesSemantics(
        label: 'Play',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    expect(
      tester.widget<Opacity>(_in(find.byType(Opacity))).opacity,
      ZodiannStates.disabledOpacity,
    );
    await tester.tap(find.byType(ZodiannPlayButton));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('the keyboard focus ring is round', (tester) async {
    await pumpInApp(tester, _button(onPressed: () {}));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final ring =
        tester
                .widget<CustomPaint>(
                  _in(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.foregroundPainter is ZodiannFocusRingPainter,
                    ),
                  ),
                )
                .foregroundPainter!
            as ZodiannFocusRingPainter;
    expect(ring.show, isTrue);
    expect(ring.radius, 24);
  });
}
