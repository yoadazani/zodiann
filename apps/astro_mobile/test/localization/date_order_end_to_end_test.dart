// ZOD-L10-010: the saved English date order reaches every date in the real app
// (L-12): the wheel's field, dialogs, the saved list's meta and the default
// square name; Hebrew stays day.month.year whatever is saved.
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/restore/last_state_codec.dart';
import 'package:astro_mobile/src/saved/save_current_square.dart';
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:feature_square/feature_square.dart'
    show SquareState, squareStateProvider, squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../restore/support/relaunch_support.dart';
import '../saved/fake_square_store.dart';
import '../support/page_harness.dart';
import 'support/memory_settings_store.dart';

final _now = DateTime.utc(2026, 11, 9, 12);

Future<ProviderContainer> _start(
  WidgetTester t, {
  required Map<String, Object> settings,
}) => startApp(
  t,
  MemorySettingsStore({lastScreenKey.name: 'wheel', ...settings}),
);

/// What the wheel field should show for [_now] under [rule], in the device zone.
String _expected(ProviderContainer c, DateFormatRule rule) =>
    rule.formatDateTime(localWallClock(_now, c.read(wheelTimeZoneProvider)));

String _wheelField(WidgetTester t) =>
    t.widget<EditableText>(find.byType(EditableText).first).controller.text;

void main() {
  group('the real app', () {
    testWidgets('English month/day/year: the wheel field reads month first, '
        'and follows a live change', (t) async {
      final c = await _start(t, settings: {'dateOrder': 'mdy'});
      c.read(wheelStateProvider.notifier).setMoment(_now);
      await t.pump();
      const mdy = DateFormatRule(hebrew: false, order: DateOrder.monthDayYear);
      const dmy = DateFormatRule(hebrew: false);
      expect(_wheelField(t), _expected(c, mdy));
      expect(_wheelField(t), startsWith('11/'));
      c.read(dateOrderProvider.notifier).replaceWith(DateOrder.dayMonthYear);
      await t.pump();
      await t.pump();
      expect(_wheelField(t), _expected(c, dmy));
      expect(_wheelField(t), startsWith('09/'));
    });

    testWidgets('Hebrew keeps day.month.year with month/day/year saved', (
      t,
    ) async {
      final c = await _start(
        t,
        settings: {'dateOrder': 'mdy', 'language': 'he'},
      );
      expect(c.read(dateOrderProvider), DateOrder.monthDayYear);
      c.read(wheelStateProvider.notifier).setMoment(_now);
      await t.pump();
      expect(_wheelField(t), _expected(c, const DateFormatRule(hebrew: true)));
      expect(_wheelField(t), startsWith('9.'));
    });

    testWidgets('a dialog route sees the saved order', (t) async {
      await _start(t, settings: {'dateOrder': 'mdy'});
      late DateFormatRule seen;
      final context = t.element(find.byType(Scaffold).first);
      showDialog<void>(
        context: context,
        builder: (dialogContext) {
          seen = DateFormatRule.of(dialogContext);
          return const SizedBox();
        },
      );
      await t.pumpAndSettle();
      expect(seen.monthFirst, isTrue);
    });
  });

  group('saved squares', () {
    SquareConfig square() => SquareConfig(
      id: 'a',
      name: 'A',
      mode: SquareMode.dates,
      anchor: OffsetDateTime(DateTime.utc(2026, 8, 11, 21), 180),
      size: 9,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026, 11, 9, 23, 30),
    );

    testWidgets('the row meta follows the order; Hebrew does not', (t) async {
      Future<void> pump(Locale locale, DateOrder order) => pumpAt(
        t,
        DateOrderScope(
          order: order,
          child: SavedSquareRow(square: square(), compact: false),
        ),
        width: 1200,
        locale: locale,
        overrides: [
          squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
      );
      await pump(const Locale('en'), DateOrder.monthDayYear);
      expect(find.text('Anchor 08/12/2026'), findsOneWidget);
      expect(find.text('11.9.26'), findsOneWidget);
      await pump(const Locale('en'), DateOrder.dayMonthYear);
      expect(find.text('Anchor 12/08/2026'), findsOneWidget);
      expect(find.text('9.11.26'), findsOneWidget);
      await pump(const Locale('he'), DateOrder.monthDayYear);
      expect(find.textContaining('12.8.2026'), findsOneWidget);
      expect(find.text('9.11.26'), findsOneWidget);
    });
  });

  group('the save dialog in the real app', () {
    for (final (order, expected) in [
      ('mdy', '01/04/2024'),
      ('dmy', '04/01/2024'),
    ]) {
      testWidgets('suggests a name in the saved order (($order))', (t) async {
        final c = await startApp(
          t,
          MemorySettingsStore({'dateOrder': order}),
          squareStore: FakeSquareStore([]),
        );
        c.read(squareStateProvider.notifier)
          ..setMode(SquareMode.dates)
          ..setAnchor(OffsetDateTime(DateTime.utc(2024, 1, 4), 0));
        c.read(appRouterProvider).go('/saved');
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(ZodiannButton, 'Save current square'));
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        final field = t.widget<EditableText>(find.byType(EditableText).last);
        expect(field.controller.text, endsWith(expected));
      });
    }
  });

  group('the default name keeps the order in force when it was made', () {
    testWidgets('month-first, day-first and Hebrew', (t) async {
      final state = SquareState(
        anchor: OffsetDateTime(DateTime.utc(2024, 1, 4), 0),
        mode: SquareMode.dates,
        size: 9,
        stepHours: 4,
        customSize: false,
      );
      late ZodiannLocalizations en;
      late ZodiannLocalizations he;
      await pumpAt(
        t,
        Builder(
          builder: (context) {
            en = ZodiannLocalizations.of(context);
            return const SizedBox();
          },
        ),
        width: 400,
      );
      await pumpAt(
        t,
        Builder(
          builder: (context) {
            he = ZodiannLocalizations.of(context);
            return const SizedBox();
          },
        ),
        width: 400,
        locale: const Locale('he'),
      );
      const dmy = DateFormatRule(hebrew: false);
      const mdy = DateFormatRule(hebrew: false, order: DateOrder.monthDayYear);
      expect(
        defaultSquareName(state, en, rule: dmy),
        '${en.squareModeDates} 04/01/2024',
      );
      expect(
        defaultSquareName(state, en, rule: mdy),
        '${en.squareModeDates} 01/04/2024',
      );
      expect(
        defaultSquareName(
          state,
          he,
          rule: const DateFormatRule(
            hebrew: true,
            order: DateOrder.monthDayYear,
          ),
        ),
        '${he.squareModeDates} 4.1.2024',
      );
    });
  });
}
