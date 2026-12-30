// ZOD-L10-003 / ZOD-SET-002 Task 1: the language choice (System, Hebrew,
// English) is saved under `language`, loaded at startup, and changes the shown
// language at once (L-3). `system` follows the device at each launch.
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/localization/language.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import 'support/memory_settings_store.dart';

const _he = Locale('he');
const _en = Locale('en');
const _supported = [_en, _he];

Future<({LanguageChoice choice, Locale locale})> _start(
  MemorySettingsStore store,
  List<Locale> device,
) => loadLanguageStart(
  store: store,
  deviceLocales: device,
  supported: _supported,
);

StorageException _failure(StorageFailureKind kind) =>
    StorageException(kind, 'test failure');

Future<void> _flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _Device extends Notifier<List<Locale>> {
  @override
  List<Locale> build() => const [_en];
}

final _deviceState = NotifierProvider<_Device, List<Locale>>(_Device.new);

/// A container whose device languages can change while it runs.
ProviderContainer _container({
  MemorySettingsStore? store,
  LanguageChoice choice = LanguageChoice.english,
  Locale locale = _en,
}) {
  final container = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      initialLanguageChoiceProvider.overrideWithValue(choice),
      initialAppLocaleProvider.overrideWithValue(locale),
      deviceLocalesProvider.overrideWith((ref) => ref.watch(_deviceState)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('names', () {
    test('each choice round-trips and the saved names are the contract', () {
      expect(languageChoiceName(LanguageChoice.system), 'system');
      expect(languageChoiceName(LanguageChoice.hebrew), 'he');
      expect(languageChoiceName(LanguageChoice.english), 'en');
      for (final c in LanguageChoice.values) {
        expect(languageChoiceFromName(languageChoiceName(c)), c);
      }
    });

    test('anything else is not a choice', () {
      for (final bad in [null, '', 'fr', 'SYSTEM', ' he']) {
        expect(languageChoiceFromName(bad), isNull, reason: '$bad');
      }
    });
  });

  group('loadLanguageStart', () {
    test('a saved system follows the device and writes nothing', () async {
      final store = MemorySettingsStore({languageKey.name: 'system'});
      final got = await _start(store, const [_he]);
      expect(got.choice, LanguageChoice.system);
      expect(got.locale, _he);
      expect(store.writes, 0);
      expect((await _start(store, const [Locale('fr')])).locale, _en);
    });

    test(
      'a saved he or en is a concrete choice, whatever the device says',
      () async {
        final he = await _start(
          MemorySettingsStore({languageKey.name: 'he'}),
          const [_en],
        );
        expect((he.choice, he.locale), (LanguageChoice.hebrew, _he));
        final en = await _start(
          MemorySettingsStore({languageKey.name: 'en'}),
          const [_he],
        );
        expect((en.choice, en.locale), (LanguageChoice.english, _en));
      },
    );

    test('a first launch detects, saves the concrete code and gives that '
        'choice', () async {
      final store = MemorySettingsStore();
      final got = await _start(store, const [Locale('he', 'IL')]);
      expect((got.choice, got.locale), (LanguageChoice.hebrew, _he));
      expect(store.values[languageKey.name], 'he');
    });

    test('an unknown or wrong-typed saved value is a first launch', () async {
      for (final bad in <Object>['fr', '', 7]) {
        final store = MemorySettingsStore({languageKey.name: bad});
        final got = await _start(store, const [_he]);
        expect(got.choice, LanguageChoice.hebrew, reason: '$bad');
        expect(store.values[languageKey.name], 'he', reason: '$bad');
      }
    });

    test('an unreadable store resolves from the device, concrete, and '
        'writes nothing', () async {
      final store = MemorySettingsStore()
        ..readError = _failure(StorageFailureKind.unavailable);
      final got = await _start(store, const [_he]);
      expect((got.choice, got.locale), (LanguageChoice.hebrew, _he));
      expect(store.writes, 0);
    });

    test('loadOrDetectLanguage keeps returning the locale', () async {
      final store = MemorySettingsStore({languageKey.name: 'system'});
      expect(
        await loadOrDetectLanguage(
          store: store,
          deviceLocales: const [_he],
          supported: _supported,
        ),
        _he,
      );
      expect(store.writes, 0);
    });
  });

  group('LanguageChoiceController.choose', () {
    test('english to hebrew shows Hebrew at once and saves he', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      c.read(languageChoiceProvider.notifier).choose(LanguageChoice.hebrew);
      expect(c.read(languageChoiceProvider), LanguageChoice.hebrew);
      expect(c.read(appLocaleProvider), _he);
      await _flush();
      expect(store.values[languageKey.name], 'he');
    });

    test('system shows the device language and saves system', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      c.read(_deviceState.notifier).state = const [_he];
      c.read(languageChoiceProvider.notifier).choose(LanguageChoice.system);
      expect(c.read(appLocaleProvider), _he);
      await _flush();
      expect(store.values[languageKey.name], 'system');
    });

    test('system reads the phone language now, not the one cached when the '
        'app started (I1)', () async {
      final c = _container(store: MemorySettingsStore());
      expect(c.read(deviceLocalesProvider), const [_en]);
      c.read(_deviceState.notifier).state = const [_he];
      c.read(languageChoiceProvider.notifier).choose(LanguageChoice.system);
      expect(c.read(appLocaleProvider), _he);
    });

    test('choosing the current choice writes nothing', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      c.read(languageChoiceProvider.notifier).choose(LanguageChoice.english);
      await _flush();
      expect(store.writes, 0);
    });

    test('a failed write keeps the new language for the session', () async {
      final store = MemorySettingsStore()
        ..writeError = _failure(StorageFailureKind.full);
      final c = _container(store: store);
      c.read(languageChoiceProvider.notifier).choose(LanguageChoice.hebrew);
      await _flush();
      expect(c.read(languageChoiceProvider), LanguageChoice.hebrew);
      expect(c.read(appLocaleProvider), _he);
    });

    test('no store: the language still changes', () {
      final c = _container();
      c.read(languageChoiceProvider.notifier).choose(LanguageChoice.hebrew);
      expect(c.read(appLocaleProvider), _he);
    });

    test('three quick choices end shown and stored as the last one', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      final n = c.read(languageChoiceProvider.notifier);
      n
        ..choose(LanguageChoice.hebrew)
        ..choose(LanguageChoice.system)
        ..choose(LanguageChoice.english);
      await _flush();
      expect(c.read(languageChoiceProvider), LanguageChoice.english);
      expect(c.read(appLocaleProvider), _en);
      expect(store.values[languageKey.name], 'en');
    });
  });

  group('replaceWith and reset', () {
    test('set the choice and the locale together and write nothing', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      final n = c.read(languageChoiceProvider.notifier);
      n.replaceWith(LanguageChoice.system, _he);
      expect(c.read(languageChoiceProvider), LanguageChoice.system);
      expect(c.read(appLocaleProvider), _he);
      n.reset(LanguageChoice.english, _en);
      expect(c.read(languageChoiceProvider), LanguageChoice.english);
      expect(c.read(appLocaleProvider), _en);
      await _flush();
      expect(store.writes, 0);
    });
  });
}
