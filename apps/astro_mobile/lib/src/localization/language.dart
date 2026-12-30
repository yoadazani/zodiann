import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import 'language_choice.dart';

/// The English locale: the fallback when the device asks for nothing the app
/// supports (L-2).
const Locale _fallback = Locale('en');

/// The supported language the device asks for (L-2): the device's languages
/// in the order the user listed them, the first one the app supports wins.
/// Region and script are ignored (`he_IL`, `en_GB`, `zh_Hans_CN`), and the
/// legacy Hebrew code `iw` counts as `he` (dart:ui maps it). Nothing supported
/// gives English.
///
/// [supported] is the app's list (`ZodiannLocalizations.supportedLocales`), so
/// adding a language is a new translation file, not a code change (L-1). The
/// result is always one of its entries.
Locale resolveDeviceLanguage(
  List<Locale> deviceLocales,
  List<Locale> supported,
) {
  for (final device in deviceLocales) {
    for (final candidate in supported) {
      if (candidate.languageCode == device.languageCode) return candidate;
    }
  }
  return supported.firstWhere(
    (l) => l.languageCode == _fallback.languageCode,
    orElse: () => _fallback,
  );
}

/// Where the language choice is saved: `he`, `en` or `system` (see
/// `LanguageChoice`). `languageChoiceFromName` and [loadLanguageStart] are the
/// only reader of the value; ZOD-SET-007 (`UserSettings`) reads and writes the
/// same key through them.
const SettingsKey<String> languageKey = SettingsKey<String>('language');

/// The language the app starts in (L-2) and the choice that gives it. A saved
/// `system` follows the device and writes nothing; a saved `he` or `en` always
/// wins; otherwise the device language is detected, saved as its concrete code,
/// and returned, so the detection runs once and never overwrites a later
/// choice. The returned choice is always concrete unless `system` was saved.
///
/// An invalid saved value (outside [supported], or of the wrong type) is not a
/// choice: it is treated as a first launch. Storage failures never stop the
/// app: an unreadable store resolves from the device and writes nothing, and a
/// failed write still returns the detected language (the next launch detects
/// again, which is right because nothing was saved). Other errors are
/// bugs and propagate.
///
/// Storage failures are announced by the store itself: `main()` builds it with
/// a `StorageFailureReporter`, and `bootstrapOverrides` keeps what that reporter
/// says during this call and replays it to the storage banner (ZOD-NFR-014).
Future<({LanguageChoice choice, Locale locale})> loadLanguageStart({
  required SettingsStore store,
  required List<Locale> deviceLocales,
  List<Locale>? supported,
}) async {
  final languages = supported ?? ZodiannLocalizations.supportedLocales;
  ({LanguageChoice choice, Locale locale}) detected() {
    final locale = resolveDeviceLanguage(deviceLocales, languages);
    return (choice: concreteChoiceFor(locale), locale: locale);
  }

  String? saved;
  try {
    saved = await store.read(languageKey);
  } on StorageException catch (e) {
    switch (e.kind) {
      case StorageFailureKind.unavailable || StorageFailureKind.full:
        return detected();
      case StorageFailureKind.corrupt || StorageFailureKind.unsupportedVersion:
        saved = null;
    }
  }
  if (saved == languageChoiceName(LanguageChoice.system)) {
    return (
      choice: LanguageChoice.system,
      locale: resolveDeviceLanguage(deviceLocales, languages),
    );
  }
  if (saved != null) {
    for (final language in languages) {
      if (language.languageCode == saved) {
        return (choice: concreteChoiceFor(language), locale: language);
      }
    }
  }
  final start = detected();
  try {
    await store.write(languageKey, start.locale.languageCode);
  } on StorageException {
    // Not saved; the next launch detects again.
  }
  return start;
}

/// The language the app starts in: [loadLanguageStart]'s locale.
Future<Locale> loadOrDetectLanguage({
  required SettingsStore store,
  required List<Locale> deviceLocales,
  List<Locale>? supported,
}) async => (await loadLanguageStart(
  store: store,
  deviceLocales: deviceLocales,
  supported: supported,
)).locale;
