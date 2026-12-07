// ZOD-WHL-016: the Time panel's back and forward buttons: what a tap moves,
// their order and chevrons in both directions, the supported-range edge, the
// date field, keyboard and screen-reader use, and narrow large text.
// ZOD-WHL-017: the play button between them.
import 'package:astro_core/astro_core.dart' show SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/test_moment.dart';
import '../support/transport_harness.dart';

const _day = Duration(hours: 24);
const _hour = Duration(hours: 1);

Finder _button(String label) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == label,
);

ZodiannIconData _chevron(WidgetTester tester, String label) => tester
    .widget<ZodiannIcon>(
      find.descendant(of: _button(label), matching: find.byType(ZodiannIcon)),
    )
    .icon;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_button(label));
  await tester.pumpAndSettle();
}

DateTime _moment(WidgetTester tester) => transportState(tester).moment;

String _fieldText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pump();
}

/// The accessible name of the row button holding the primary focus, or null.
String? _focusedButton() {
  final context = FocusManager.instance.primaryFocus?.context;
  return context
          ?.findAncestorWidgetOfExactType<ZodiannIconButton>()
          ?.semanticLabel ??
      context
          ?.findAncestorWidgetOfExactType<ZodiannPlayButton>()
          ?.semanticLabel;
}

const _tick = WheelController.playbackInterval;

Finder _playButton() => find.byType(ZodiannPlayButton);

ZodiannPlayButton _playWidget(WidgetTester tester) =>
    tester.widget<ZodiannPlayButton>(_playButton());

WheelController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelTransportRow)))
        .read(wheelStateProvider.notifier);

/// Presses play or pause. Never settles: a running playback never does.
Future<void> _pressPlay(WidgetTester tester) async {
  await tester.tap(_playButton());
  await tester.pump();
}

Future<void> _tabTo(WidgetTester tester, String label) async {
  for (var i = 0; i < 20 && _focusedButton() != label; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(_focusedButton(), label);
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void _expectEnabled(WidgetTester tester, String label, bool enabled) {
  expect(
    tester.getSemantics(find.bySemanticsLabel(label)),
    isSemantics(
      label: label,
      isButton: true,
      hasEnabledState: true,
      isEnabled: enabled,
    ),
    reason: label,
  );
}

void main() {
  setUpAll(loadWheelMediumFonts);

  for (final step in WheelStep.values) {
    testWidgets('each tap moves exactly one ${step.name}', (tester) async {
      await pumpTransport(tester);
      ProviderScope.containerOf(tester.element(find.byType(WheelTransportRow)))
          .read(wheelStateProvider.notifier)
          .setStep(step);
      await tester.pumpAndSettle();
      await _tap(tester, 'Forward');
      expect(_moment(tester), testMoment.add(step.length));
      await _tap(tester, 'Back');
      await _tap(tester, 'Back');
      expect(_moment(tester), testMoment.subtract(step.length));
      expect(transportState(tester).pointerLongitude, 0);
    });
  }

  testWidgets('choosing another step changes what a tap moves', (tester) async {
    await pumpTransport(tester);
    await _tap(tester, 'Forward');
    expect(_moment(tester), testMoment.add(_day));
    await tester.tap(find.text('Hour'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Forward');
    expect(_moment(tester), testMoment.add(_day + _hour));
  });

  testWidgets('English: back is on the left and points left', (tester) async {
    await pumpTransport(tester);
    expect(
      tester.getCenter(_button('Back')).dx,
      lessThan(tester.getCenter(_button('Forward')).dx),
    );
    expect(_chevron(tester, 'Back'), ZodiannIcons.chevL);
    expect(_chevron(tester, 'Forward'), ZodiannIcons.chevR);
  });

  testWidgets('Hebrew: back is on the right, points right and goes back', (
    tester,
  ) async {
    await pumpTransport(tester, locale: const Locale('he'));
    expect(
      tester.getCenter(_button('אחורה')).dx,
      greaterThan(tester.getCenter(_button('קדימה')).dx),
    );
    expect(_chevron(tester, 'אחורה'), ZodiannIcons.chevR);
    expect(_chevron(tester, 'קדימה'), ZodiannIcons.chevL);
    await _tap(tester, 'אחורה');
    expect(_moment(tester), testMoment.subtract(_day));
  });

  testWidgets('at the first supported moment Back is disabled', (tester) async {
    await pumpTransport(tester, initial: SupportedDateRange.start);
    _expectEnabled(tester, 'Back', false);
    _expectEnabled(tester, 'Forward', true);
    await _tap(tester, 'Back');
    expect(_moment(tester), SupportedDateRange.start);
    await _tap(tester, 'Forward');
    expect(_moment(tester), SupportedDateRange.start.add(_day));
    _expectEnabled(tester, 'Back', true);
  });

  testWidgets('at the last supported moment Forward is disabled', (
    tester,
  ) async {
    await pumpTransport(tester, initial: SupportedDateRange.end);
    _expectEnabled(tester, 'Forward', false);
    _expectEnabled(tester, 'Back', true);
    await _tap(tester, 'Forward');
    expect(_moment(tester), SupportedDateRange.end);
    await _tap(tester, 'Back');
    expect(_moment(tester), SupportedDateRange.end.subtract(_day));
    _expectEnabled(tester, 'Forward', true);
  });

  testWidgets('the step control changes which buttons are enabled', (
    tester,
  ) async {
    await pumpTransport(tester, initial: SupportedDateRange.start.add(_hour));
    _expectEnabled(tester, 'Back', false);
    await tester.tap(find.text('Hour'));
    await tester.pumpAndSettle();
    _expectEnabled(tester, 'Back', true);
  });

  testWidgets('typed text is applied first, then the step', (tester) async {
    await pumpTransport(tester);
    await _type(tester, '15/03/2027 08:00');
    await _tap(tester, 'Forward');
    expect(_moment(tester), DateTime.utc(2027, 3, 16, 6));
    expect(_fieldText(tester), '16/03/2027 08:00');
  });

  testWidgets('a screen-reader tap applies typed text first', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpTransport(tester);
    await _type(tester, '15/03/2027 08:00');
    tester.semantics.tap(find.semantics.byLabel('Forward'));
    await tester.pumpAndSettle();
    expect(_moment(tester), DateTime.utc(2027, 3, 16, 6));
    expect(_fieldText(tester), '16/03/2027 08:00');
    semantics.dispose();
  });

  testWidgets('a button disabled when pressed does not step', (tester) async {
    await pumpTransport(tester, initial: SupportedDateRange.start);
    await _type(tester, '15/03/2027 08:00');
    await _tap(tester, 'Back');
    expect(_moment(tester), DateTime.utc(2027, 3, 15, 6));
  });

  testWidgets('invalid typed text stays; the step moves the last moment', (
    tester,
  ) async {
    await pumpTransport(tester);
    await _type(tester, 'abc');
    await _tap(tester, 'Forward');
    expect(_moment(tester), testMoment.add(_day));
    expect(_fieldText(tester), 'abc');
    expect(find.textContaining('Enter the date and time like'), findsOneWidget);
  });

  testWidgets('Tab reaches the buttons; Enter and Space step once', (
    tester,
  ) async {
    await pumpTransport(tester);
    await _tabTo(tester, 'Back');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_moment(tester), testMoment.subtract(_day));
    await _press(tester, LogicalKeyboardKey.space);
    expect(_moment(tester), testMoment.subtract(_day * 2));
  });

  testWidgets('a disabled button is never focused', (tester) async {
    await pumpTransport(tester, initial: SupportedDateRange.start);
    final focused = <String?>{};
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      focused.add(_focusedButton());
    }
    expect(focused, contains('Forward'));
    expect(focused, isNot(contains('Back')));
  });

  testWidgets('reaching the edge by keyboard leaves nothing armed', (
    tester,
  ) async {
    await pumpTransport(tester, initial: SupportedDateRange.start.add(_day));
    // By Tab, not requestFocus, so there is an earlier focus to fall back to.
    await _tabTo(tester, 'Back');
    await _press(tester, LogicalKeyboardKey.enter);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<WheelStepControl>(),
      isNull,
    );
    expect(_moment(tester), SupportedDateRange.start);
    expect(transportState(tester).step, WheelStep.day);
  });

  for (final (language, back, forward) in const [
    ('en', 'Back', 'Forward'),
    ('he', 'אחורה', 'קדימה'),
  ]) {
    testWidgets('after the first edge, Tab goes on to Play, then Forward, '
        '$language', (tester) async {
      await pumpTransport(
        tester,
        locale: Locale(language),
        initial: SupportedDateRange.start.add(_day),
      );
      await _tabTo(tester, back);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(_focusedButton(), isNull);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_focusedButton(), language == 'he' ? 'ניגון' : 'Play');
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_focusedButton(), forward);
    });
  }

  testWidgets('after the last edge, Shift+Tab goes back to Back', (
    tester,
  ) async {
    await pumpTransport(
      tester,
      initial: SupportedDateRange.end.subtract(_day),
      // Something after the row, so Shift+Tab cannot reach Back by wrapping.
      after: ZodiannButton(label: 'After', onPressed: () {}),
    );
    await _tabTo(tester, 'Forward');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_focusedButton(), isNull);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(_focusedButton(), 'Back');
  });

  for (final (language, play, pause) in const [
    ('en', 'Play', 'Pause'),
    ('he', 'ניגון', 'השהיה'),
  ]) {
    testWidgets('play starts, pause stops, and the name follows, $language', (
      tester,
    ) async {
      await pumpTransport(tester, locale: Locale(language));
      expect(_playWidget(tester).semanticLabel, play);
      expect(_playWidget(tester).playing, isFalse);
      await _pressPlay(tester);
      expect(_playWidget(tester).semanticLabel, pause);
      expect(_playWidget(tester).playing, isTrue);
      await tester.pump(_tick);
      expect(_moment(tester), testMoment.add(_day));
      await _pressPlay(tester);
      expect(_playWidget(tester).semanticLabel, play);
      await tester.pump(_tick);
      expect(_moment(tester), testMoment.add(_day));
    });
  }

  testWidgets('typed text is applied first, then playback steps from it', (
    tester,
  ) async {
    await pumpTransport(tester);
    await _type(tester, '15/03/2027 08:00');
    await _pressPlay(tester);
    await tester.pump(_tick);
    expect(_moment(tester), DateTime.utc(2027, 3, 16, 6));
    _controller(tester).pause();
  });

  testWidgets('a screen-reader play applies typed text first', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpTransport(tester);
    await _type(tester, '15/03/2027 08:00');
    tester.semantics.tap(find.semantics.byLabel('Play'));
    await tester.pump();
    await tester.pump(_tick);
    expect(_moment(tester), DateTime.utc(2027, 3, 16, 6));
    _controller(tester).pause();
    semantics.dispose();
  });

  testWidgets('Back and Forward step without stopping playback', (
    tester,
  ) async {
    await pumpTransport(tester);
    await _pressPlay(tester);
    await tester.tap(_button('Forward'));
    await tester.pump();
    expect(_moment(tester), testMoment.add(_day));
    await tester.tap(_button('Back'));
    await tester.pump();
    expect(_moment(tester), testMoment);
    expect(transportState(tester).playing, isTrue);
    _controller(tester).pause();
  });

  testWidgets('at the last supported moment play is disabled', (tester) async {
    await pumpTransport(tester, initial: SupportedDateRange.end);
    expect(_playWidget(tester).onPressed, isNull);
    _expectEnabled(tester, 'Play', false);
    await _pressPlay(tester);
    expect(transportState(tester).playing, isFalse);
  });

  Future<void> playToTheEndByKeyboard(WidgetTester tester) async {
    await pumpTransport(
      tester,
      initial: SupportedDateRange.end.subtract(_day),
      after: ZodiannButton(label: 'After', onPressed: () {}),
    );
    await _tabTo(tester, 'Play');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(_tick);
    await tester.pumpAndSettle();
    expect(transportState(tester).playing, isFalse);
    expect(_playWidget(tester).onPressed, isNull);
    final context = FocusManager.instance.primaryFocus?.context;
    expect(_focusedButton(), isNull);
    expect(context?.findAncestorWidgetOfExactType<WheelStepControl>(), isNull);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_moment(tester), SupportedDateRange.end);
    expect(transportState(tester).step, WheelStep.day);
  }

  testWidgets('playing to the end by keyboard: one Tab goes on past the row', (
    tester,
  ) async {
    await playToTheEndByKeyboard(tester);
    await _press(tester, LogicalKeyboardKey.tab);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ZodiannButton>()
          ?.label,
      'After',
    );
  });

  testWidgets('playing to the end by keyboard: one Shift+Tab goes to Back', (
    tester,
  ) async {
    await playToTheEndByKeyboard(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(_focusedButton(), 'Back');
  });

  testWidgets('the zone label ends the row', (tester) async {
    await pumpTransport(tester);
    final label = find.descendant(
      of: find.byType(WheelTransportRow),
      matching: find.byType(WheelTimeZoneLabel),
    );
    expect(label, findsOneWidget);
    expect(find.textContaining('Asia/Jerusalem'), findsOneWidget);
    expect(find.textContaining('UTC+2'), findsOneWidget);
    expect(
      tester.getTopLeft(label).dx,
      greaterThan(tester.getTopRight(_button('Forward')).dx),
    );
  });

  for (final (language, back, forward) in const [
    ('en', 'Back', 'Forward'),
    ('he', 'אחורה', 'קדימה'),
  ]) {
    testWidgets('narrow, large text, long zone name, $language', (
      tester,
    ) async {
      await pumpTransport(
        tester,
        locale: Locale(language),
        screen: 320,
        // The Time panel's body on a 320 px phone.
        width: 254,
        textScale: 2,
        zoneName: 'America/Argentina/Buenos_Aires',
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(
          find
              .descendant(
                of: _playButton(),
                matching: find.byType(DecoratedBox),
              )
              .first,
        ),
        const Size(48, 48),
      );
      for (final label in [back, forward]) {
        final box = find
            .descendant(of: _button(label), matching: find.byType(DecoratedBox))
            .first;
        expect(tester.getSize(box), const Size(46, 46), reason: label);
      }
    });
  }
}
