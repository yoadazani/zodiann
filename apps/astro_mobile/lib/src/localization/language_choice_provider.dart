import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../storage/settings_store_provider.dart';
import '../storage/settings_write_queue.dart';
import 'app_locale_provider.dart';
import 'device_locales_provider.dart';
import 'language.dart';
import 'language_choice.dart';

/// The choice the app started with, set by `main()` through
/// `bootstrapOverrides` (the saved one, or the concrete detected language on a
/// first launch). Tests override it.
final Provider<LanguageChoice> initialLanguageChoiceProvider =
    Provider<LanguageChoice>((ref) => LanguageChoice.system);

/// The language choice (ZOD-L10-003, ZOD-SET-002). Choosing changes the shown
/// language at once, with no restart, and saves it under [languageKey].
///
/// **One owner for the `language` key's value format.** [languageChoiceName],
/// [languageChoiceFromName] and `loadLanguageStart` are the only reader and
/// writer; ZOD-SET-007 (`UserSettings`) must reuse them, and stop this
/// controller writing the key itself in the same change.
///
/// **One source of truth for what is shown:** [choose], [replaceWith] and
/// [reset] each change the choice and [appLocaleProvider] in one synchronous
/// step, so callers make a single call and the two never drift apart.
///
/// **App-level, not a feature contract** (ARCH-3).
final class LanguageChoiceController extends Notifier<LanguageChoice> {
  @override
  LanguageChoice build() => ref.read(initialLanguageChoiceProvider);

  /// Shows [choice] and saves it. Choosing the current choice does nothing.
  /// For [LanguageChoice.system] the phone's language is read again, not the
  /// one cached when the app started. A failed write keeps the new language
  /// for the session: the store has already reported it to the banner.
  void choose(LanguageChoice choice) {
    if (choice == state) return;
    final Locale locale;
    switch (choice) {
      case LanguageChoice.system:
        ref.invalidate(deviceLocalesProvider);
        locale = resolveDeviceLanguage(
          ref.read(deviceLocalesProvider),
          ZodiannLocalizations.supportedLocales,
        );
      case LanguageChoice.hebrew:
        locale = const Locale('he');
      case LanguageChoice.english:
        locale = const Locale('en');
    }
    state = choice;
    ref.read(appLocaleProvider.notifier).set(locale);
    final store = ref.read(settingsStoreProvider);
    if (store == null) return;
    // The shared queue keeps the order and lets "Delete all data" hold writes.
    ref
        .read(settingsWriteQueueProvider)
        .enqueue(() => store.write(languageKey, languageChoiceName(choice)));
  }

  /// Shows [choice] and [locale] without writing (ZOD-DAT-008): the import has
  /// just written them, so the screen only has to follow the disk.
  void replaceWith(LanguageChoice choice, Locale locale) {
    state = choice;
    ref.read(appLocaleProvider.notifier).set(locale);
  }

  /// Back to the first-launch language without writing (ZOD-DAT-010): the
  /// wipe has just cleared the store. Same effect as [replaceWith].
  void reset(LanguageChoice choice, Locale locale) =>
      replaceWith(choice, locale);
}

/// See [LanguageChoiceController].
final NotifierProvider<LanguageChoiceController, LanguageChoice>
languageChoiceProvider =
    NotifierProvider<LanguageChoiceController, LanguageChoice>(
      LanguageChoiceController.new,
    );
