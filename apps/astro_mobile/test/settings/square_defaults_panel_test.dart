// ZOD-SET-004: the Square defaults panel: the default mode, the default size
// and the step in date and time mode. No golden: the golden harness lives in
// shared_ui and covers its components only (nothing in apps/astro_mobile), so
// the panel is checked by content, semantics and geometry.
import 'package:astro_mobile/src/settings/square_defaults_panel.dart';
import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../localization/support/memory_settings_store.dart';
import '../support/page_harness.dart';

List<Override> _overrides(
  MemorySettingsStore store, [
  SquareDefaults? initial,
]) => [
  settingsStoreProvider.overrideWithValue(store),
  if (initial != null) initialSquareDefaultsProvider.overrideWithValue(initial),
  // What bootstrapOverrides does: the Square screen reads the setting.
  squareDefaultsProvider.overrideWith(
    (ref) => ref.watch(squareDefaultsSettingProvider),
  ),
];

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  MemorySettingsStore? store,
  SquareDefaults? initial,
  double width = 1100,
  double height = 900,
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  // A second pump in one test starts from a fresh provider scope.
  await tester.pumpWidget(const SizedBox());
  await pumpAt(
    tester,
    const SquareDefaultsPanel(),
    width: width,
    height: height,
    locale: locale,
    textScale: textScale,
    overrides: _overrides(store ?? MemorySettingsStore(), initial),
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(SquareDefaultsPanel)),
    listen: false,
  );
}

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

Finder _mode() => find.byType(ZodiannSegmentedControl<SquareMode>);
Finder _size() => find.byType(ZodiannSegmentedControl<int>);
Finder _stepper() => find.byType(ZodiannOrbStepper);

void main() {
  group('content', () {
    testWidgets('English: the value keeps the left-to-right direction', (
      tester,
    ) async {
      await _pump(tester);
      expect(
        Directionality.of(
          tester.element(find.byKey(const ValueKey('zodiann-stepper-value'))),
        ),
        TextDirection.ltr,
      );
    });

    testWidgets('English: the three rows with the factory values', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      expect(find.text('Square defaults'), findsOneWidget);
      for (final s in [
        'Default mode',
        'Numbers',
        'Dates',
        'Date and time',
        'Default size',
        '9×9',
        '13×13',
        '17×17',
        '21×21',
        'Step in date and time mode',
        '4 hours',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(
        tester.getSemantics(find.text('Dates')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('17×17')),
        isSemantics(isSelected: true),
      );
      for (final other in [
        'Numbers',
        'Date and time',
        '9×9',
        '13×13',
        '21×21',
      ]) {
        expect(
          tester.getSemantics(find.text(other)),
          isNot(isSemantics(isSelected: true)),
          reason: other,
        );
      }
      handle.dispose();
    });

    testWidgets('rows are in order: mode, size, step', (tester) async {
      await _pump(tester);
      final mode = tester.getTopLeft(find.text('Default mode')).dy;
      final size = tester.getTopLeft(find.text('Default size')).dy;
      final step = tester
          .getTopLeft(find.text('Step in date and time mode'))
          .dy;
      expect(mode, lessThan(size));
      expect(size, lessThan(step));
    });

    testWidgets('shows the saved defaults', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        initial: const SquareDefaults(
          mode: SquareMode.numbers,
          size: 9,
          stepHours: 6,
        ),
      );
      expect(
        tester.getSemantics(find.text('Numbers')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('9×9')),
        isSemantics(isSelected: true),
      );
      expect(find.text('6 hours'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Hebrew: the design strings, and the stepper mirrors', (
      tester,
    ) async {
      await _pump(tester, locale: const Locale('he'));
      for (final s in [
        'ברירות מחדל לריבוע',
        'מצב ברירת מחדל',
        'מספרים',
        'תאריכים',
        'תאריך ושעה',
        'גודל ברירת מחדל',
        'צעד במצב תאריך ושעה',
        '4 שעות',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      // A Hebrew phrase with a number in it reads right to left: the value
      // takes the language's direction, not the stepper's default.
      expect(
        Directionality.of(
          tester.element(find.byKey(const ValueKey('zodiann-stepper-value'))),
        ),
        TextDirection.rtl,
      );
      // The minus button is on the start side: the right in Hebrew.
      expect(
        tester
            .getCenter(find.byKey(const ValueKey('zodiann-stepper-minus-area')))
            .dx,
        greaterThan(
          tester
              .getCenter(
                find.byKey(const ValueKey('zodiann-stepper-plus-area')),
              )
              .dx,
        ),
      );
      // The start side is the right: the label is right of its control.
      expect(
        tester.getTopLeft(find.text('צעד במצב תאריך ושעה')).dx,
        greaterThan(tester.getTopLeft(_stepper()).dx),
      );
    });

    testWidgets('the step wording for 1 and 2 hours, English and Hebrew', (
      tester,
    ) async {
      await _pump(
        tester,
        initial: const SquareDefaults(
          mode: SquareMode.dates,
          size: 17,
          stepHours: 1,
        ),
      );
      expect(find.text('1 hour'), findsOneWidget);
      await _pump(
        tester,
        locale: const Locale('he'),
        initial: const SquareDefaults(
          mode: SquareMode.dates,
          size: 17,
          stepHours: 2,
        ),
      );
      expect(find.text('שעתיים'), findsOneWidget);
    });

    testWidgets('the stepper buttons have the approved names', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      expect(
        find.bySemanticsLabel('Decrease step by one hour'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Increase step by one hour'),
        findsOneWidget,
      );
      await _pump(tester, locale: const Locale('he'));
      expect(find.bySemanticsLabel('הקטנת הצעד בשעה אחת'), findsOneWidget);
      expect(find.bySemanticsLabel('הגדלת הצעד בשעה אחת'), findsOneWidget);
      handle.dispose();
    });
  });

  group('changing the defaults', () {
    testWidgets('a mode, a size and the step are applied and saved', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final store = MemorySettingsStore();
      final container = await _pump(tester, store: store);

      await tester.tap(find.text('Date and time'));
      await tester.pump();
      await tester.tap(find.text('9×9'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Increase step by one hour'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Increase step by one hour'));
      await tester.pump();
      await _flush(tester);

      expect(
        container.read(squareDefaultsSettingProvider),
        const SquareDefaults(mode: SquareMode.datetime, size: 9, stepHours: 6),
      );
      expect(store.values, {
        'squareDefaultMode': 'datetime',
        'squareDefaultSize': 9,
        'squareDefaultStepHours': 6,
      });
      expect(find.text('6 hours'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Decrease step by one hour'));
      await tester.pump();
      await _flush(tester);
      expect(store.values['squareDefaultStepHours'], 5);
      expect(find.text('5 hours'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('tapping the current value writes nothing', (tester) async {
      final store = MemorySettingsStore();
      await _pump(tester, store: store);
      await tester.tap(find.text('Dates'));
      await tester.tap(find.text('17×17'));
      await _flush(tester);
      expect(store.writes, 0);
    });

    testWidgets('the stepper is inert at 1 and at 24', (tester) async {
      final handle = tester.ensureSemantics();
      final store = MemorySettingsStore();
      final container = await _pump(
        tester,
        store: store,
        initial: const SquareDefaults(
          mode: SquareMode.dates,
          size: 17,
          stepHours: 1,
        ),
      );
      await tester.tap(find.bySemanticsLabel('Decrease step by one hour'));
      await _flush(tester);
      expect(container.read(squareDefaultsSettingProvider).stepHours, 1);

      await _pump(
        tester,
        store: store,
        initial: const SquareDefaults(
          mode: SquareMode.dates,
          size: 17,
          stepHours: 24,
        ),
      );
      final c2 = ProviderScope.containerOf(
        tester.element(find.byType(SquareDefaultsPanel)),
        listen: false,
      );
      await tester.tap(find.bySemanticsLabel('Increase step by one hour'));
      await _flush(tester);
      expect(c2.read(squareDefaultsSettingProvider).stepHours, 24);
      expect(store.writes, 0);
      handle.dispose();
    });

    testWidgets(
      'an existing square state is untouched, a new one takes the defaults',
      (tester) async {
        final container = await _pump(tester);
        final existing = container.read(squareStateProvider);
        expect(existing.stepHours, 4);

        await tester.tap(find.text('Numbers'));
        await tester.pump();
        await tester.tap(find.text('21×21'));
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Increase step by one hour'));
        await tester.pump();

        expect(container.read(squareStateProvider), same(existing));
        container.invalidate(squareStateProvider);
        final fresh = container.read(squareStateProvider);
        expect(fresh.mode, SquareMode.numbers);
        expect(fresh.size, 21);
        expect(fresh.stepHours, 5);
      },
    );
  });

  group('layout', () {
    for (final locale in const [Locale('en'), Locale('he')]) {
      for (final width in [1100.0, 834.0, 390.0, 320.0]) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
            '${locale.languageCode} at $width px, text scale $scale: no '
            'overflow, 44 px targets',
            (tester) async {
              final handle = tester.ensureSemantics();
              await _pump(
                tester,
                width: width,
                height: 1600,
                locale: locale,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              // Both buttons sit inside the stepper's bordered box (the row
              // must not stretch the stepper: its plus button follows the
              // control's edge, not the box's).
              final box = tester.getRect(
                find.byKey(const ValueKey('zodiann-stepper-box')),
              );
              for (final key in const [
                'zodiann-stepper-minus-area',
                'zodiann-stepper-plus-area',
              ]) {
                final c = tester.getCenter(find.byKey(ValueKey(key)));
                expect(box.inflate(1).contains(c), isTrue, reason: key);
              }
              for (final finder in [_mode(), _size(), _stepper()]) {
                final size = tester.getSize(finder);
                expect(size.height, greaterThanOrEqualTo(minTarget - 0.5));
              }
              final names = locale.languageCode == 'he'
                  ? ['מספרים', 'תאריכים', 'תאריך ושעה']
                  : ['Numbers', 'Dates', 'Date and time'];
              for (final name in names) {
                final rect = tester.getSemantics(find.text(name)).rect.size;
                expect(rect.height, greaterThanOrEqualTo(minTarget));
              }
              handle.dispose();
            },
          );
        }
      }
    }
  });
}
