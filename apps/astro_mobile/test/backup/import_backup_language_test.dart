// ZOD-L10-003 / ZOD-SET-002 Task 3: an import shows the language choice and the
// date order from the file at once, and a key the file lacks returns to its
// default (an older backup has no dateOrder).
import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:astro_mobile/src/backup/backup_gateways.dart';
import 'package:astro_mobile/src/backup/import_backup.dart';
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:shared_ui/shared_ui.dart' show DateOrder;

import '../localization/support/memory_settings_store.dart';
import '../saved/fake_square_store.dart';

String _backup(Map<String, Object> settings) => BackupFile(
  exportedAt: DateTime.utc(2026),
  settings: settings,
  squares: const [],
).encode();

class _Rig {
  _Rig(this.pickText, {List<Locale> device = const [Locale('en')]})
    : settings = MemorySettingsStore({'language': 'en', 'dateOrder': 'mdy'}) {
    container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(settings),
        squareStoreProvider.overrideWithValue(FakeSquareStore([])),
        deviceLocalesProvider.overrideWithValue(device),
        initialAppLocaleProvider.overrideWithValue(const Locale('en')),
        initialLanguageChoiceProvider.overrideWithValue(LanguageChoice.english),
        initialDateOrderProvider.overrideWithValue(DateOrder.monthDayYear),
        pickBackupProvider.overrideWithValue(() async => pickText),
      ],
    );
    addTearDown(container.dispose);
  }

  final MemorySettingsStore settings;
  final String pickText;
  late final ProviderContainer container;

  Future<void> import() async {
    final session = container.read(importBackupProvider)();
    await session.pick();
    expect(await session.apply(), ImportResult.done);
  }

  LanguageChoice get choice => container.read(languageChoiceProvider);
  Locale? get locale => container.read(appLocaleProvider);
  DateOrder get order => container.read(dateOrderProvider);
}

void main() {
  test('language system and dateOrder mdy show at once', () async {
    final rig = _Rig(
      _backup({'language': 'system', 'dateOrder': 'mdy'}),
      device: const [Locale('he')],
    );
    rig.container
        .read(dateOrderProvider.notifier)
        .replaceWith(DateOrder.dayMonthYear);
    await rig.import();
    expect(rig.choice, LanguageChoice.system);
    expect(rig.locale, const Locale('he'));
    expect(rig.order, DateOrder.monthDayYear);
    expect(rig.settings.values['language'], 'system');
  });

  test(
    'a backup without dateOrder returns the order to day/month/year',
    () async {
      final rig = _Rig(_backup({'language': 'he'}));
      expect(rig.order, DateOrder.monthDayYear);
      await rig.import();
      expect(rig.order, DateOrder.dayMonthYear);
      expect(rig.choice, LanguageChoice.hebrew);
      expect(rig.locale, const Locale('he'));
    },
  );

  test('a dateOrder of an unknown value ends at day/month/year', () async {
    final rig = _Rig(_backup({'language': 'en', 'dateOrder': 'zzz'}));
    await rig.import();
    expect(rig.order, DateOrder.dayMonthYear);
  });

  test(
    'a backup without a language key applies the concrete device language',
    () async {
      final rig = _Rig(
        _backup({'dateOrder': 'dmy'}),
        device: const [Locale('he')],
      );
      await rig.import();
      expect(rig.choice, LanguageChoice.hebrew);
      expect(rig.locale, const Locale('he'));
      expect(rig.settings.values['language'], 'he');
    },
  );
}
