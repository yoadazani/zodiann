import 'package:feature_square/feature_square.dart' show squareStateProvider;
import 'package:feature_wheel/feature_wheel.dart' show wheelStateProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../localization/app_locale_provider.dart';
import '../localization/device_locales_provider.dart';
import '../localization/language.dart';
import '../storage/settings_store_provider.dart';
import '../storage/square_store_provider.dart';
import '../storage/storage_failure.dart';
import '../theme/theme_mode_provider.dart';
import 'square_defaults_store.dart';

/// What confirming "Delete all data" does (ZOD-DAT-010; DATA-10, L-2).
///
/// The Your data panel owns the button, the confirmation dialog and the
/// re-entry guard, and calls this only after an explicit confirm (ZOD-SET-005).
///
/// It clears the saved settings and deletes the saved squares, and returns the
/// running app to its first-launch state in place (no restart): the language is
/// detected again from the device (and saved, as on a first launch), the theme
/// follows the system, the square defaults are the factory ones, and the Square
/// and Wheel screens' retained state is rebuilt from those on their next visit.
///
/// **Each in-memory state follows its own operation's actual result.** Both
/// operations are always attempted. When the settings clear succeeded (or no
/// settings store is bound) the settings-derived state is reset, whatever the
/// squares result; when it failed, that state is left alone because the
/// settings are still saved. A failed operation never reports success: its
/// `StorageException` goes to the storage banner (the wipe reports it itself, in
/// case the store was built without a reporter; the banner merge is
/// idempotent) and the wipe returns normally. Any other error is a bug: it is
/// rethrown after both operations were attempted and, when the settings were
/// cleared, after the reset (for the settings error, with no reset: their state
/// is unknown), and the panel reports it. A bug in the language step leaves the
/// memory unreset and is reported.
///
/// A theme or square-default change made while the wipe runs is not guaranteed
/// to be wiped from storage; it does end reset in memory.
///
/// Saved squares are reached through [squareStoreProvider], which nothing binds
/// until ZOD-DAT-002; with none bound they are skipped.
final deleteAllDataProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    final theme = ref.read(themeModeProvider.notifier);
    final defaults = ref.read(squareDefaultsSettingProvider.notifier);
    final settingsStore = ref.read(settingsStoreProvider);
    final squareStore = ref.read(squareStoreProvider);
    final reporter = ref.read(storageFailureReporterProvider);

    // A write queued just before the confirm must not land after the clear.
    await theme.settled();
    await defaults.settled();

    Object? settingsBug;
    StackTrace? settingsBugStack;
    var settingsCleared = settingsStore == null;
    if (settingsStore != null) {
      try {
        await settingsStore.clear();
        settingsCleared = true;
      } on StorageException catch (failure) {
        reporter.report(failure);
      } on Object catch (error, stack) {
        settingsBug = error;
        settingsBugStack = stack;
      }
    }

    Object? squaresBug;
    StackTrace? squaresBugStack;
    if (squareStore != null) {
      try {
        await squareStore.deleteAll();
      } on StorageException catch (failure) {
        reporter.report(failure);
      } on Object catch (error, stack) {
        squaresBug = error;
        squaresBugStack = stack;
      }
    }

    // The settings state is unknown: change nothing in memory.
    if (settingsBug != null) {
      Error.throwWithStackTrace(settingsBug, settingsBugStack!);
    }

    if (settingsCleared) {
      // A change made while the clears ran is written before we reset.
      await theme.settled();
      await defaults.settled();
      // The language first: if it throws, nothing is half reset.
      // Read again, not the first wipe's value: the phone's language can change
      // while the app runs.
      ref.invalidate(deviceLocalesProvider);
      final deviceLocales = ref.read(deviceLocalesProvider);
      final language = settingsStore == null
          ? resolveDeviceLanguage(
              deviceLocales,
              ZodiannLocalizations.supportedLocales,
            )
          : await loadOrDetectLanguage(
              store: settingsStore,
              deviceLocales: deviceLocales,
            );
      // No await from here: the reset is applied as one step.
      theme.reset();
      defaults.reset();
      ref.read(appLocaleProvider.notifier).set(language);
      ref.invalidate(squareStateProvider);
      ref.invalidate(wheelStateProvider);
    }

    if (squaresBug != null) {
      Error.throwWithStackTrace(squaresBug, squaresBugStack!);
    }
  };
});
