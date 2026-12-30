// ZOD-SET-002: the Language and region panel: the language control (applied at
// once, no restart, L-3), the English date order (L-12), the read-only time
// format (L-13) and the read-only device time zone (NFR-A3).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:astro_mobile/src/settings/language_region_panel.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../localization/support/memory_settings_store.dart';
import '../support/page_harness.dart';

/// Summer time (UTC+3) from April to October, UTC+2 otherwise: enough to see
/// the row follow daylight saving.
final class _DstZone implements LocalTimeZone {
  @override
  int offsetMinutesAt(DateTime utc) =>
      utc.month >= 4 && utc.month <= 10 ? 180 : 120;
}

/// The invisible direction and word-joiner marks the row adds around the Latin
/// runs (L-7), removed so the visible text can be compared.
String _visible(String s) => s.replaceAll(RegExp('[\u2066\u2069\u2060]'), '');

List<Override> _overrides({
  LocalTimeZone zone = const _FixedZone(120),
  String? name = 'Asia/Jerusalem',
  DateTime? now,
  LanguageChoice choice = LanguageChoice.english,
}) => [
  wheelTimeZoneProvider.overrideWithValue(zone),
  deviceZoneNameProvider.overrideWithValue(name),
  wheelClockProvider.overrideWithValue(
    () => now ?? DateTime.utc(2026, 1, 15, 10),
  ),
  initialLanguageChoiceProvider.overrideWithValue(choice),
];

final class _FixedZone implements LocalTimeZone {
  const _FixedZone(this.minutes);
  final int minutes;
  @override
  int offsetMinutesAt(DateTime utc) => minutes;
}

Finder _inPanel(Finder f) =>
    find.descendant(of: find.byType(LanguageRegionPanel), matching: f);
Finder _language() => find.byType(ZodiannSegmentedControl<LanguageChoice>);

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

/// The real app on `/settings`, English, with [store] bound.
Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  MemorySettingsStore store, {
  List<Locale> device = const [Locale('en')],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        deviceLocalesProvider.overrideWithValue(device),
        initialAppLocaleProvider.overrideWithValue(const Locale('en')),
        initialLanguageChoiceProvider.overrideWithValue(LanguageChoice.english),
        appRouterProvider.overrideWith((ref) {
          final router = buildAppRouter(
            initialLocation: AppRoute.settings.path,
            screenBuilder: appScreenFor,
          );
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

void main() {
  group('content', () {
    testWidgets('English: the four rows with the mock copy', (tester) async {
      await pumpAt(
        tester,
        const LanguageRegionPanel(),
        width: 1100,
        overrides: _overrides(),
      );
      for (final s in [
        'Language and region',
        'Language',
        'System',
        'עברית',
        'English',
        'Date order in English',
        'Hebrew always uses day.month.year',
        'Day/month/year',
        'Month/day/year',
        'Time format',
        '24-hour, in both languages',
        'Time zone',
        '4-hour steps are measured in absolute time',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      final zone = tester.widget<Text>(find.textContaining('Asia'));
      expect(_visible(zone.data!), 'Device, Asia/Jerusalem (UTC+2)');
    });

    testWidgets('Hebrew: the design strings and the approved hints', (
      tester,
    ) async {
      await pumpAt(
        tester,
        const LanguageRegionPanel(),
        width: 1100,
        locale: const Locale('he'),
        overrides: _overrides(),
      );
      for (final s in [
        'שפה ואזור',
        'שפה',
        'מערכת',
        'עברית',
        'English',
        'סדר התאריך באנגלית',
        'בעברית, סדר התאריך הוא תמיד יום.חודש.שנה',
        'יום/חודש/שנה',
        'חודש/יום/שנה',
        'תבנית שעה',
        '24 שעות, בשתי השפות',
        'אזור זמן',
        'מרווחים של 4 שעות מחושבים לפי זמן מוחלט',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      final zone = tester.widget<Text>(find.textContaining('Asia'));
      expect(_visible(zone.data!), 'המכשיר, Asia/Jerusalem (UTC+2)');
    });

    testWidgets('the selected segment follows the saved choice', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpAt(
        tester,
        const LanguageRegionPanel(),
        width: 1100,
        overrides: _overrides(choice: LanguageChoice.hebrew),
      );
      expect(
        tester.getSemantics(_inPanel(find.text('עברית'))),
        isSemantics(isSelected: true),
      );
      for (final other in ['System', 'English']) {
        expect(
          tester.getSemantics(_inPanel(find.text(other))),
          isNot(isSemantics(isSelected: true)),
        );
      }
      handle.dispose();
    });

    testWidgets('time format and zone rows are read-only', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAt(
        tester,
        const LanguageRegionPanel(),
        width: 1100,
        overrides: _overrides(),
      );
      for (final f in [
        find.text('24-hour, in both languages'),
        find.textContaining('Asia'),
      ]) {
        expect(tester.getSemantics(f), isNot(isSemantics(hasTapAction: true)));
        expect(tester.getSemantics(f), isNot(isSemantics(isFocusable: true)));
      }
      handle.dispose();
    });
  });

  group('the time zone row is calculated, never fixed', () {
    Future<String> zoneText(
      WidgetTester tester, {
      required LocalTimeZone zone,
      String? name = 'Asia/Jerusalem',
      DateTime? now,
    }) async {
      await pumpAt(
        tester,
        const LanguageRegionPanel(),
        width: 1100,
        overrides: _overrides(zone: zone, name: name, now: now),
      );
      final text = tester.widget<Text>(find.textContaining('UTC'));
      return _visible(text.data!);
    }

    testWidgets('follows daylight saving at the clock now', (tester) async {
      expect(
        await zoneText(
          tester,
          zone: _DstZone(),
          now: DateTime.utc(2026, 7, 15),
        ),
        'Device, Asia/Jerusalem (UTC+3)',
      );
      expect(
        await zoneText(
          tester,
          zone: _DstZone(),
          now: DateTime.utc(2026, 1, 15),
        ),
        'Device, Asia/Jerusalem (UTC+2)',
      );
    });

    testWidgets('a half-hour zone shows UTC+5:30 and a western one UTC-3', (
      tester,
    ) async {
      expect(
        await zoneText(
          tester,
          zone: FixedOffsetTimeZone(330),
          name: 'Asia/Kolkata',
        ),
        'Device, Asia/Kolkata (UTC+5:30)',
      );
      expect(
        await zoneText(
          tester,
          zone: FixedOffsetTimeZone(-180),
          name: 'America/Sao_Paulo',
        ),
        'Device, America/Sao_Paulo (UTC-3)',
      );
    });

    testWidgets('no zone name shows the offset alone', (tester) async {
      expect(
        await zoneText(tester, zone: FixedOffsetTimeZone(180), name: null),
        'Device (UTC+3)',
      );
    });
  });

  group('switching', () {
    testWidgets('choosing עברית re-renders the open screen at once, saved', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final store = MemorySettingsStore();
      final container = await _pumpApp(tester, store);
      expect(find.text('Language and region'), findsOneWidget);

      await tester.tap(_inPanel(find.text('עברית')));
      await tester.pumpAndSettle();
      expect(container.read(languageChoiceProvider), LanguageChoice.hebrew);
      expect(container.read(appLocaleProvider), const Locale('he'));
      expect(find.text('שפה ואזור'), findsOneWidget);
      expect(find.text('Language and region'), findsNothing);
      expect(
        Directionality.of(tester.element(find.text('שפה ואזור'))),
        TextDirection.rtl,
      );
      expect(
        tester.getSemantics(_inPanel(find.text('עברית'))),
        isSemantics(isSelected: true),
      );
      await _flush(tester);
      expect(store.values['language'], 'he');

      await tester.tap(_inPanel(find.text('English')));
      await tester.pumpAndSettle();
      expect(find.text('Language and region'), findsOneWidget);
      await _flush(tester);
      expect(store.values['language'], 'en');
      handle.dispose();
    });

    testWidgets('choosing System shows the device language and saves system', (
      tester,
    ) async {
      final store = MemorySettingsStore();
      final container = await _pumpApp(
        tester,
        store,
        device: const [Locale('he')],
      );
      await tester.tap(_inPanel(find.text('System')));
      await tester.pumpAndSettle();
      expect(container.read(languageChoiceProvider), LanguageChoice.system);
      expect(container.read(appLocaleProvider), const Locale('he'));
      expect(find.text('שפה ואזור'), findsOneWidget);
      await _flush(tester);
      expect(store.values['language'], 'system');
    });

    testWidgets('the date order is stored, in either language', (tester) async {
      final store = MemorySettingsStore();
      final container = await _pumpApp(tester, store);
      await tester.tap(_inPanel(find.text('Month/day/year')));
      await tester.pumpAndSettle();
      expect(container.read(dateOrderProvider), DateOrder.monthDayYear);
      await _flush(tester);
      expect(store.values['dateOrder'], 'mdy');

      // In a Hebrew interface the row is still there and still stores the
      // English preference; the hint says Hebrew is fixed.
      await tester.tap(_inPanel(find.text('עברית')));
      await tester.pumpAndSettle();
      expect(
        find.text('בעברית, סדר התאריך הוא תמיד יום.חודש.שנה'),
        findsOneWidget,
      );
      await tester.tap(_inPanel(find.text('יום/חודש/שנה')));
      await tester.pumpAndSettle();
      await _flush(tester);
      expect(store.values['dateOrder'], 'dmy');
      expect(container.read(appLocaleProvider), const Locale('he'));
    });

    testWidgets('tapping the selected option writes nothing', (tester) async {
      final store = MemorySettingsStore();
      await _pumpApp(tester, store);
      await tester.tap(_inPanel(find.text('English')));
      await tester.tap(_inPanel(find.text('Day/month/year')));
      await tester.pumpAndSettle();
      await _flush(tester);
      expect(store.values.containsKey('language'), isFalse);
      expect(store.values.containsKey('dateOrder'), isFalse);
    });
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
              await pumpAt(
                tester,
                const LanguageRegionPanel(),
                width: width,
                height: 2000,
                locale: locale,
                textScale: scale,
                overrides: _overrides(),
              );
              expect(tester.takeException(), isNull);
              final names = locale.languageCode == 'he'
                  ? [
                      'מערכת',
                      'עברית',
                      'English',
                      'יום/חודש/שנה',
                      'חודש/יום/שנה',
                    ]
                  : [
                      'System',
                      'עברית',
                      'English',
                      'Day/month/year',
                      'Month/day/year',
                    ];
              for (final name in names) {
                final size = tester
                    .getSemantics(_inPanel(find.text(name)))
                    .rect
                    .size;
                expect(
                  size.height,
                  greaterThanOrEqualTo(minTarget),
                  reason: name,
                );
                expect(
                  size.width,
                  greaterThanOrEqualTo(minTarget),
                  reason: name,
                );
              }
              if (width < 700) {
                // A phone: each control sits below its label.
                expect(
                  tester.getTopLeft(_language()).dy,
                  greaterThanOrEqualTo(
                    tester
                        .getBottomLeft(
                          find.text(
                            locale.languageCode == 'he' ? 'שפה' : 'Language',
                          ),
                        )
                        .dy,
                  ),
                );
              }
              handle.dispose();
            },
          );
        }
      }
    }
  });
}
