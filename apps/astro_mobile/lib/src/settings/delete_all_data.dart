import 'dart:async' show Zone, unawaited;
import 'dart:io' show Directory;

import 'package:feature_square/feature_square.dart' show squareStateProvider;
import 'package:feature_wheel/feature_wheel.dart' show wheelStateProvider;
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../backup/backup_directory.dart';
import '../export_files/export_directory.dart';
import '../localization/device_locales_provider.dart';
import '../localization/language.dart';
import '../localization/language_choice.dart';
import '../localization/language_choice_provider.dart';
import '../restore/last_state_restore.dart';
import '../storage/settings_store_provider.dart';
import '../storage/settings_write_queue.dart';
import '../storage/square_store_provider.dart';
import '../storage/storage_failure.dart';
import '../theme/theme_mode_provider.dart';
import 'date_order_store.dart';
import 'square_defaults_store.dart';

/// How "Delete all data" ended (ZOD-DAT-008).
enum DeleteAllResult {
  /// The wipe ran (a storage failure in it is reported to the banner and still
  /// counts as run).
  done,

  /// Another operation (an import) holds the settings write queue, so nothing
  /// was touched: the user can try again once it has finished.
  busy,
}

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
/// **No settings write can land after the clear.** The wipe holds the
/// [SettingsWriteQueue] first (waiting for the writes in flight), so a setting
/// the user changes while the wipe runs is kept, not written. When the clear
/// succeeded those held writes are discarded (the screen shows first-launch
/// values, so the disk must hold none); when it failed they are run, because
/// the settings are still saved and the screen still shows the user's choice.
///
/// **Each in-memory state follows its own operation's actual result.** Both
/// operations are always attempted. When the settings clear succeeded (or no
/// settings store is bound) the settings-derived state is reset, whatever the
/// squares result; when it failed, that state is left alone because the
/// settings are still saved. A failed operation never reports success: its
/// `StorageException` goes to the storage banner (the wipe reports it itself, in
/// case the store was built without a reporter; the banner merge is
/// idempotent) and the wipe returns normally.
///
/// Any other error is a bug and is rethrown for the panel to report, always
/// after both operations were attempted: a bug in clearing the settings leaves
/// their state unknown, so nothing is reset; a bug in the squares delete or in
/// the language re-detection does not stop the reset (the language then falls
/// back to the device language, without saving it).
///
/// The saved last screen and screen states (ZOD-DAT-007) are cleared with the
/// settings and the holder of the startup records is discarded; the app stays
/// on the current screen, and no screen is written again until the next
/// navigation.
///
/// Saved squares are reached through [squareStoreProvider], which startup binds
/// (ZOD-DAT-002); with none bound (it could not be opened) they are skipped.
///
/// When an import already holds the settings queue the wipe does nothing and
/// returns [DeleteAllResult.busy] (the import and the wipe must not interleave).
final deleteAllDataProvider = Provider<Future<DeleteAllResult> Function()>((
  ref,
) {
  Future<DeleteAllResult>? running;
  Future<DeleteAllResult> wipe() async {
    final theme = ref.read(themeModeProvider.notifier);
    final defaults = ref.read(squareDefaultsSettingProvider.notifier);
    final dateOrder = ref.read(dateOrderProvider.notifier);
    final settingsStore = ref.read(settingsStoreProvider);
    final squareStore = ref.read(squareStoreProvider);
    final reporter = ref.read(storageFailureReporterProvider);
    final queue = ref.read(settingsWriteQueueProvider);

    // Nothing is in flight after this, and later writes wait for the release.
    // An import holds the queue too: then nothing is touched (not even the
    // export leftovers below) and the caller is told.
    try {
      await queue.hold();
    } on StateError {
      return DeleteAllResult.busy;
    }
    // ZOD-DAT-008: the app's own temporary export file goes too (a copy the
    // user saved elsewhere is theirs and is never touched). Not awaited and it
    // never fails the wipe: it is best effort and must not change the timing of
    // the reset below.
    unawaited(_removeExportLeftover(ref.read(backupDirectoryProvider)));
    // ZOD-XLS-011: so do the Excel export files, except one being shared or
    // shared less than an hour ago (a receiving app may still read it).
    unawaited(
      wipeExportFiles(
        ref.read(exportDirectoryProvider),
        ref.read(exportShareTrackerProvider),
      ),
    );
    var settingsCleared = settingsStore == null;
    try {
      Object? settingsBug;
      StackTrace? settingsBugStack;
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
        if (squaresBug != null) {
          Zone.current.handleUncaughtError(squaresBug, squaresBugStack!);
        }
        Error.throwWithStackTrace(settingsBug, settingsBugStack!);
      }

      Object? languageBug;
      StackTrace? languageBugStack;
      if (settingsCleared) {
        // The language first, so the reset below is applied as one step.
        var deviceLocales = const <Locale>[];
        ({LanguageChoice choice, Locale locale}) language;
        try {
          // Read again, not the first wipe's value: the phone's language can
          // change while the app runs.
          ref.invalidate(deviceLocalesProvider);
          deviceLocales = ref.read(deviceLocalesProvider);
          language = settingsStore == null
              ? _detected(deviceLocales)
              : await loadLanguageStart(
                  store: settingsStore,
                  deviceLocales: deviceLocales,
                );
        } on Object catch (error, stack) {
          // A bug, not a storage failure: still show a first-launch language.
          languageBug = error;
          languageBugStack = stack;
          language = _detected(deviceLocales);
        }
        // No await from here: the reset is applied as one step.
        theme.reset();
        defaults.reset();
        dateOrder.reset();
        ref
            .read(languageChoiceProvider.notifier)
            .reset(language.choice, language.locale);
        // Dropped first: invalidating a screen state that was never built does
        // not take its startup record (ZOD-DAT-007, D4).
        ref.read(lastStateRestoreProvider).discard();
        ref.invalidate(squareStateProvider);
        ref.invalidate(wheelStateProvider);
      }

      // The first bug is rethrown (the panel reports it); any other is
      // reported too, never lost.
      final bugs = <(Object, StackTrace)>[
        if (languageBug != null) (languageBug, languageBugStack!),
        if (squaresBug != null) (squaresBug, squaresBugStack!),
      ];
      for (final other in bugs.skip(1)) {
        Zone.current.handleUncaughtError(other.$1, other.$2);
      }
      if (bugs.isNotEmpty) {
        Error.throwWithStackTrace(bugs.first.$1, bugs.first.$2);
      }
    } finally {
      queue.release(discard: settingsCleared);
    }
    return DeleteAllResult.done;
  }

  // A second call while a wipe runs joins it (the panel can be rebuilt, which
  // clears its own re-entry guard, while the wipe is still going).
  return () => running ??= wipe().whenComplete(() => running = null);
});

Future<void> _removeExportLeftover(
  Future<Directory> Function() directory,
) async {
  try {
    await deleteBackupLeftovers(await directory());
  } on Object {
    // No temporary directory to look in: nothing to delete.
  }
}

/// The first-launch language when nothing could be read: the device language,
/// as a concrete choice (what a first launch saves).
({LanguageChoice choice, Locale locale}) _detected(List<Locale> deviceLocales) {
  final locale = resolveDeviceLanguage(
    deviceLocales,
    ZodiannLocalizations.supportedLocales,
  );
  return (choice: concreteChoiceFor(locale), locale: locale);
}
