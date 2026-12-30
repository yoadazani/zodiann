// ZOD-L10-003 / ZOD-SET-002 Task 3: main() loads the language choice and the
// English date order before the first frame.
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart' show DateOrder;

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

Future<ProviderContainer> _bootstrap(
  MemorySettingsStore store,
  List<Locale> device,
) async {
  final reporter = StorageFailureReporter();
  addTearDown(reporter.dispose);
  final overrides = await bootstrapOverrides(
    store: store,
    reporter: reporter,
    deviceLocales: device,
    ephemeris: FakeEphemerisDependencies().dependencies,
  );
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a saved system starts as system, in the device language', () async {
    final store = MemorySettingsStore({'language': 'system'});
    final c = await _bootstrap(store, const [Locale('he')]);
    expect(c.read(languageChoiceProvider), LanguageChoice.system);
    expect(c.read(appLocaleProvider), const Locale('he'));
    expect(store.values['language'], 'system');
  });

  test('a saved he starts as Hebrew whatever the device says', () async {
    final c = await _bootstrap(MemorySettingsStore({'language': 'he'}), const [
      Locale('en'),
    ]);
    expect(c.read(languageChoiceProvider), LanguageChoice.hebrew);
    expect(c.read(appLocaleProvider), const Locale('he'));
  });

  test('a first launch starts on the concrete detected language', () async {
    final store = MemorySettingsStore();
    final c = await _bootstrap(store, const [Locale('he', 'IL')]);
    expect(c.read(languageChoiceProvider), LanguageChoice.hebrew);
    expect(store.values['language'], 'he');
  });

  test('a saved dateOrder mdy starts as month/day/year', () async {
    final c = await _bootstrap(
      MemorySettingsStore({'language': 'en', 'dateOrder': 'mdy'}),
      const [Locale('en')],
    );
    expect(c.read(dateOrderProvider), DateOrder.monthDayYear);
  });

  test('no saved date order starts day/month/year and writes none', () async {
    final store = MemorySettingsStore({'language': 'en'});
    final c = await _bootstrap(store, const [Locale('en')]);
    expect(c.read(dateOrderProvider), DateOrder.dayMonthYear);
    expect(store.values.containsKey('dateOrder'), isFalse);
  });
}
