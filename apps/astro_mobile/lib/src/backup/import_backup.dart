import 'dart:async' show Zone;

import 'package:feature_square/feature_square.dart' show squareStateProvider;
import 'package:feature_wheel/feature_wheel.dart' show wheelStateProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareConfig;
import 'package:shared_storage/shared_storage.dart';

import '../localization/device_locales_provider.dart';
import '../localization/language.dart';
import '../localization/language_choice_provider.dart';
import '../saved/save_current_square.dart' show squareIdGeneratorProvider;
import '../saved/saved_squares_provider.dart';
import '../restore/last_state_codec.dart' show lastScreenKey, lastStateKeyNames;
import '../restore/last_state_restore.dart';
import '../settings/date_order_store.dart';
import '../settings/square_defaults_store.dart';
import '../storage/settings_store_provider.dart';
import '../storage/settings_write_queue.dart';
import '../storage/square_store_provider.dart';
import '../storage/storage_failure.dart';
import '../theme/theme_mode_provider.dart';
import 'backup_file.dart';
import 'backup_gateways.dart';

/// The file's squares do not fit next to the saved ones (DATA-2). Nothing was
/// imported.
final class BackupTooManySquaresException implements Exception {
  /// Creates the refusal.
  const BackupTooManySquaresException(this.stored, this.inFile);

  /// How many squares are stored (damaged rows included).
  final int stored;

  /// How many squares the file holds.
  final int inFile;

  @override
  String toString() =>
      'BackupTooManySquaresException: $inFile in the file, $stored stored';
}

/// What a validated file would do (ZOD-DAT-008): shown in the confirmation.
final class ImportPreview {
  /// Creates the preview.
  const ImportPreview({
    required this.squaresToAdd,
    required this.stored,
    required this.settingCount,
  });

  final int squaresToAdd;
  final int stored;
  final int settingCount;
}

/// How an import ended.
enum ImportResult {
  /// The squares were added and the settings replaced.
  done,

  /// The squares were added but the settings could not be replaced.
  squaresAddedSettingsFailed,

  /// The store filled up after the preview (another save): nothing imported.
  full,

  /// Storage failed or another operation holds the settings: nothing imported.
  failed,
}

/// One import: [pick] a file and validate it, then [apply] it after the user
/// confirmed.
class ImportSession {
  ImportSession._(this._ref, this._shared);

  final Ref _ref;
  final _Shared _shared;
  BackupFile? _file;

  /// Lets the user pick a file and checks it. `null` when the picker is
  /// cancelled. Throws [BackupFormatException] for a file that is not a usable
  /// backup, [BackupTooManySquaresException] when its squares would pass 100
  /// next to the stored ones, and a `StorageException` (already reported by
  /// the store) when the stored squares cannot be counted. Nothing is written.
  Future<ImportPreview?> pick() async {
    final text = await _ref.read(pickBackupProvider)();
    if (text == null) return null;
    final file = BackupFile.decode(text);
    final stored = await _ref.read(squareStoreProvider)?.count() ?? 0;
    if (stored + file.squares.length > maxSavedSquares) {
      throw BackupTooManySquaresException(stored, file.squares.length);
    }
    _file = file;
    return ImportPreview(
      squaresToAdd: file.squares.length,
      stored: stored,
      settingCount: file.settings.keys
          .where((key) => !lastStateKeyNames.contains(key))
          .length,
    );
  }

  /// Adds the file's squares (a square keeps its id unless it clashes with a
  /// stored or repeated one, then it gets a fresh id), then replaces the
  /// settings, and shows them without a restart. Call only after [pick]
  /// returned a preview and the user confirmed. A second call while one runs
  /// joins it.
  ///
  /// The settings write queue is held for the whole import, like the wipe. A
  /// setting changed meanwhile is dropped after a successful replace (the
  /// screen shows the file's settings). After a failed replace the changes made
  /// up to that moment run first, then the screen is read back from the disk
  /// (still held, so a change made during that read is dropped with it); a
  /// failed read-back keeps them. Another import or a wipe holding the queue
  /// gives [ImportResult.failed] without writing. Any other error is a bug:
  /// rethrown after the queue is released when nothing was stored or when the
  /// squares may or may not have been stored (the saved list is refreshed
  /// either way), and reported, not thrown, once they are known to be stored,
  /// so the result still says what was added.
  Future<ImportResult> apply() async {
    final file = _file;
    if (file == null) throw StateError('apply() needs a successful pick()');
    return _shared.running ??= _run(file)
        .whenComplete(() => _shared.running = null);
  }

  Future<ImportResult> _run(BackupFile file) async {
    final settingsStore = _ref.read(settingsStoreProvider);
    final squareStore = _ref.read(squareStoreProvider);
    final reporter = _ref.read(storageFailureReporterProvider);
    final queue = _ref.read(settingsWriteQueueProvider);
    final newId = _ref.read(squareIdGeneratorProvider);

    try {
      await queue.hold();
    } on StateError {
      return ImportResult.failed;
    }
    // Released exactly once, whichever way the import ends.
    var released = false;
    void release({required bool discard}) {
      if (released) return;
      released = true;
      queue.release(discard: discard);
    }

    try {
      var added = 0;
      if (file.squares.isNotEmpty) {
        if (squareStore == null) return ImportResult.failed;
        try {
          final taken = {for (final s in await squareStore.list()) s.id};
          var configs = _freshIds(file.squares, taken, const {}, newId);
          try {
            await squareStore.addAll(configs);
          } on DuplicateSquareIdException catch (clash) {
            // A row that cannot be read has this id: list() could not see it.
            configs = _freshIds(configs, taken, clash.ids, newId);
            await squareStore.addAll(configs);
          }
          added = configs.length;
        } on SavedSquaresFullException {
          return ImportResult.full;
        } on DuplicateSquareIdException {
          return ImportResult.failed;
        } on StorageException catch (failure) {
          reporter.report(failure);
          return ImportResult.failed;
        } on Object {
          // A bug: whether the squares were stored is unknown, so the list
          // must read the store again before the error goes up.
          _refreshSaved();
          rethrow;
        }
        // What was stored is shown whatever happens to the settings next.
        _refreshSaved();
      }

      var settingsFailed = false;
      if (settingsStore != null) {
        var replaced = false;
        try {
          // The saved screen state is not part of a backup (ZOD-DAT-007, D2):
          // the file's copy is ignored. The last screen on disk is kept; the
          // wheel's and the square's saved state are dropped with the reset of
          // those screens (below), so a relaunch shows what they show. A failed
          // read takes the failed-replace path: the file's settings are not
          // written without the local last screen.
          final local = await settingsStore.readAll();
          await settingsStore.replaceAll({
            for (final entry in file.settings.entries)
              if (!lastStateKeyNames.contains(entry.key))
                entry.key: entry.value,
            // Only the last screen is kept. The wheel's and the square's saved
            // state go: the import resets both screens (below), and the disk
            // must hold what they show.
            if (local[lastScreenKey.name] case final String value)
              lastScreenKey.name: value,
          });
          replaced = true;
        } on StorageException catch (failure) {
          reporter.report(failure);
          settingsFailed = true;
        } on Object catch (error, stack) {
          // A bug. With nothing added it is the import's own failure; with the
          // squares already stored the user must still be told what happened.
          if (added == 0) rethrow;
          Zone.current.handleUncaughtError(error, stack);
          settingsFailed = true;
        }
        if (!replaced) {
          // The settings on disk are the old ones (or a partial mix when the
          // restore failed too). Let the writes made meanwhile run first, so
          // the screen then shows the disk and the disk holds the user's latest
          // choice instead of the screen losing it. The queue stays held, so a
          // write made while the screen is being read back is dropped with the
          // refresh, not split from it.
          queue.flushHeld();
          await queue.idle();
        }
        var shown = true;
        try {
          await _showSettings(settingsStore, replaced: replaced);
        } on Object catch (error, stack) {
          // The settings are on disk but the screen could not be updated: a
          // bug, reported, and the result still says what was stored. The
          // screen still shows what the user chose meanwhile, so those writes
          // are kept, not dropped.
          shown = false;
          Zone.current.handleUncaughtError(error, stack);
        }
        // Still held until here, so a setting changed while the screen was
        // being refreshed is dropped with the rest: the screen shows what is
        // on disk, so the disk must hold exactly that.
        release(discard: shown);
      }
      if (settingsFailed) {
        return added > 0
            ? ImportResult.squaresAddedSettingsFailed
            : ImportResult.failed;
      }
      return ImportResult.done;
    } finally {
      release(discard: false);
    }
  }

  void _refreshSaved() {
    _ref
      ..invalidate(savedSquaresProvider)
      ..invalidate(savedSquaresCountProvider);
  }

  /// Shows what is on disk now: the theme, the square defaults and the
  /// language, read back with the same loaders the app starts with.
  Future<void> _showSettings(
    SettingsStore store, {
    required bool replaced,
  }) async {
    _ref.invalidate(deviceLocalesProvider);
    final deviceLocales = _ref.read(deviceLocalesProvider);
    final theme = await loadThemeMode(store);
    final defaults = await loadSquareDefaults(store);
    final language = await loadLanguageStart(
      store: store,
      deviceLocales: deviceLocales,
    );
    final dateOrder = await loadDateOrder(store);
    // No await from here: the new state is applied as one step.
    _ref.read(themeModeProvider.notifier).replaceWith(theme);
    _ref.read(squareDefaultsSettingProvider.notifier).replaceWith(defaults);
    _ref
        .read(languageChoiceProvider.notifier)
        .replaceWith(language.choice, language.locale);
    _ref.read(dateOrderProvider.notifier).replaceWith(dateOrder);
    if (replaced) {
      // Dropped first: invalidating a screen state that was never built does
      // not take its startup record (ZOD-DAT-007, D4).
      _ref.read(lastStateRestoreProvider).discard();
      _ref
        ..invalidate(squareStateProvider)
        ..invalidate(wheelStateProvider);
    }
  }

  /// [squares] with a fresh id for every one whose id is in [taken], in
  /// [force], or already used earlier in the list; the others keep theirs.
  static List<SquareConfig> _freshIds(
    List<SquareConfig> squares,
    Set<String> taken,
    Set<String> force,
    String Function() newId,
  ) {
    final used = {...taken};
    final result = <SquareConfig>[];
    for (final square in squares) {
      var id = square.id;
      if (used.contains(id) || force.contains(id)) {
        do {
          id = newId();
        } while (used.contains(id) || force.contains(id));
      }
      used.add(id);
      result.add(id == square.id ? square : _withId(square, id));
    }
    return result;
  }

  static SquareConfig _withId(SquareConfig s, String id) => SquareConfig(
    id: id,
    name: s.name,
    mode: s.mode,
    anchor: s.anchor,
    stepHours: s.stepHours,
    size: s.size,
    spiralStart: s.spiralStart,
    spiralRotation: s.spiralRotation,
    highlights: s.highlights,
    createdAt: s.createdAt,
    updatedAt: s.updatedAt,
  );
}

final class _Shared {
  Future<ImportResult>? running;
}

/// Starts an import (ZOD-DAT-008; DATA-3, DATA-9). One import runs at a time;
/// see [ImportSession.apply].
final Provider<ImportSession Function()> importBackupProvider =
    Provider<ImportSession Function()>((ref) {
      final shared = _Shared();
      return () => ImportSession._(ref, shared);
    });
