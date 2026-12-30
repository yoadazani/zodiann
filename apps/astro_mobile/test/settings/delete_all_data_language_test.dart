// ZOD-L10-003 / ZOD-SET-002 Task 3: "Delete all data" returns the language
// choice and the date order to their first-launch values, the choice and the
// shown language together.
import 'dart:async';

import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:shared_ui/shared_ui.dart' show DateOrder;

import '../localization/support/memory_settings_store.dart';

/// A store whose clear has taken effect but finishes only when the gate opens.
class _GatedClear extends MemorySettingsStore {
  _GatedClear(super.initial);
  final Completer<void> gate = Completer<void>();
  final Completer<void> started = Completer<void>();

  @override
  Future<void> clear() async {
    clears++;
    values.clear();
    started.complete();
    await gate.future;
  }
}

ProviderContainer _container({
  MemorySettingsStore? store,
  List<Locale> device = const [Locale('en')],
}) {
  final c = ProviderContainer.test(
    overrides: [
      if (store != null) settingsStoreProvider.overrideWithValue(store),
      deviceLocalesProvider.overrideWithValue(device),
      initialAppLocaleProvider.overrideWithValue(const Locale('he')),
      initialLanguageChoiceProvider.overrideWithValue(LanguageChoice.hebrew),
      initialDateOrderProvider.overrideWithValue(DateOrder.monthDayYear),
    ],
  );
  return c;
}

void main() {
  test(
    'the choice and the order return to first-launch values, saved concrete',
    () async {
      final store = MemorySettingsStore({
        'language': 'system',
        'dateOrder': 'mdy',
      });
      final c = _container(store: store, device: const [Locale('en')]);
      c
          .read(languageChoiceProvider.notifier)
          .replaceWith(LanguageChoice.system, const Locale('he'));
      expect(await c.read(deleteAllDataProvider)(), DeleteAllResult.done);
      expect(c.read(languageChoiceProvider), LanguageChoice.english);
      expect(c.read(appLocaleProvider), const Locale('en'));
      expect(c.read(dateOrderProvider), DateOrder.dayMonthYear);
      expect(store.values, {'language': 'en'});
    },
  );

  test(
    'nothing bound: choice and locale are derived from the device, no write',
    () async {
      final c = _container(device: const [Locale('he')]);
      c
          .read(languageChoiceProvider.notifier)
          .replaceWith(LanguageChoice.english, const Locale('en'));
      await c.read(deleteAllDataProvider)();
      expect(c.read(languageChoiceProvider), LanguageChoice.hebrew);
      expect(c.read(appLocaleProvider), const Locale('he'));
      expect(c.read(dateOrderProvider), DateOrder.dayMonthYear);
    },
  );

  test('a bug in the language step still sets both choice and locale, then '
      'reports it', () async {
    final store = MemorySettingsStore({'language': 'he'});
    final c = _container(store: store, device: const [Locale('he')]);
    c
        .read(languageChoiceProvider.notifier)
        .replaceWith(LanguageChoice.english, const Locale('en'));
    store.readError = StateError('bug');
    await expectLater(c.read(deleteAllDataProvider)(), throwsStateError);
    expect(c.read(languageChoiceProvider), LanguageChoice.hebrew);
    expect(c.read(appLocaleProvider), const Locale('he'));
    expect(c.read(dateOrderProvider), DateOrder.dayMonthYear);
  });

  test(
    'a date-order write made while the wipe holds the queue is discarded',
    () async {
      final store = _GatedClear({'language': 'he', 'dateOrder': 'mdy'});
      final c = _container(store: store);
      final queue = c.read(settingsWriteQueueProvider);
      final wipe = c.read(deleteAllDataProvider)();
      await store.started.future;
      c.read(dateOrderProvider.notifier).set(DateOrder.dayMonthYear);
      c.read(dateOrderProvider.notifier).set(DateOrder.monthDayYear);
      store.gate.complete();
      await wipe;
      await queue.idle();
      expect(store.values.containsKey('dateOrder'), isFalse);
    },
  );
}
