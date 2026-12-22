import 'package:feature_square/feature_square.dart' show squareClockProvider;
import 'package:flutter/foundation.dart'
    show ErrorDescription, FlutterError, FlutterErrorDetails;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareConfig;
import 'package:shared_storage/shared_storage.dart';

import '../storage/square_store_provider.dart';
import 'delete_saved_square.dart';
import 'saved_squares_provider.dart';

/// Whether a rename is being written. The row's Save button is disabled
/// meanwhile, and a second rename is refused.
final NotifierProvider<RenameInFlight, bool> renameInFlightProvider =
    NotifierProvider<RenameInFlight, bool>(RenameInFlight.new);

/// The state of [renameInFlightProvider].
class RenameInFlight extends Notifier<bool> {
  @override
  bool build() => false;

  /// Sets whether a rename is in progress.
  void set(bool value) => state = value;
}

/// What the Save button of an inline rename does (ZOD-DAT-003; UC10).
///
/// Saves [square] under the trimmed name with `updatedAt` set to now (never
/// earlier than its current `updatedAt`), then reads the saved list again and
/// waits for it.
/// Returns `true` when the edit should close: the name was saved, or it is the
/// stored name already (nothing is written). Returns `false` when it should
/// stay open: a blank name, no store bound, a rename already in flight, or a
/// failure.
///
/// A `SavedSquaresFullException` (the row was deleted meanwhile and 100 other
/// squares are stored) also returns `false`, quietly.
///
/// A `StorageException` is not rethrown: the store has already reported it to
/// the storage banner and changed nothing. Any other error is a bug and is
/// reported like any framework error.
final Provider<Future<bool> Function(SquareConfig square, String name)>
renameSavedSquareProvider =
    Provider<Future<bool> Function(SquareConfig, String)>(
      (ref) =>
          (square, name) => _run(ref, square, name),
    );

Future<bool> _run(Ref ref, SquareConfig square, String name) async {
  final store = ref.read(squareStoreProvider);
  final inFlight = ref.read(renameInFlightProvider.notifier);
  // A delete in flight is refused too: this save would recreate the square.
  if (store == null ||
      ref.read(renameInFlightProvider) ||
      ref.read(deleteInFlightProvider)) {
    return false;
  }
  final trimmed = name.trim();
  if (trimmed.isEmpty) return false;
  if (trimmed == square.name) return true;
  inFlight.set(true);
  try {
    final now = ref.read(squareClockProvider)();
    final updatedAt = now.isBefore(square.updatedAt) ? square.updatedAt : now;
    await store.save(square.renamed(trimmed, updatedAt));
    if (ref.mounted) {
      ref.invalidate(savedSquaresProvider);
      // Wait for the new list, so the row never shows the old name after the
      // editor closes. A failed reload is the list's own error state.
      try {
        await ref.read(savedSquaresProvider.future);
      } on Object {
        // Shown by the screen as its load error.
      }
    }
    return true;
  } on SavedSquaresFullException {
    // The row was deleted meanwhile and the store is full, so this save would
    // be a new square: refused (ZOD-DAT-006). Nothing was written.
    return false;
  } on StorageException {
    // Reported to the banner by the store; nothing was changed.
    return false;
  } on Object catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'Zodiann saved squares',
        context: ErrorDescription('while renaming a saved square'),
      ),
    );
    return false;
  } finally {
    if (ref.mounted) inFlight.set(false);
  }
}
