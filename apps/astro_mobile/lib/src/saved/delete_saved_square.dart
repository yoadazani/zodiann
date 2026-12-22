import 'package:flutter/foundation.dart'
    show ErrorDescription, FlutterError, FlutterErrorDetails;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareConfig;
import 'package:shared_storage/shared_storage.dart';

import '../storage/square_store_provider.dart';
import 'rename_saved_square.dart';
import 'saved_squares_provider.dart';

/// Whether a delete is being written. A second delete is refused, and so is a
/// rename: `SquareStore.save` is an upsert, so a rename landing after the
/// delete would bring the square back.
final NotifierProvider<DeleteInFlight, bool> deleteInFlightProvider =
    NotifierProvider<DeleteInFlight, bool>(DeleteInFlight.new);

/// The state of [deleteInFlightProvider].
class DeleteInFlight extends Notifier<bool> {
  @override
  bool build() => false;

  /// Sets whether a delete is in progress.
  void set(bool value) => state = value;
}

/// What confirming the delete of a saved square does (ZOD-DAT-004; UC10).
///
/// The Saved squares screen owns the confirmation dialog and calls this only
/// after an explicit confirm. It deletes [SquareConfig.id] from the store,
/// then reads the saved list again and waits for it, so the row and the
/// counter change together. A square that is already gone counts as deleted
/// (the store does nothing for an unknown id).
///
/// Returns `true` when the square is gone. Returns `false` when it was not
/// deleted: no store bound, a delete or a rename already in flight, or a
/// failure.
///
/// A `StorageException` is not rethrown: the store has already reported it to
/// the storage banner and changed nothing. Any other error is a bug and is
/// reported like any framework error.
final Provider<Future<bool> Function(SquareConfig square)>
deleteSavedSquareProvider = Provider<Future<bool> Function(SquareConfig)>(
  (ref) =>
      (square) => _run(ref, square),
);

Future<bool> _run(Ref ref, SquareConfig square) async {
  final store = ref.read(squareStoreProvider);
  final inFlight = ref.read(deleteInFlightProvider.notifier);
  if (store == null ||
      ref.read(deleteInFlightProvider) ||
      ref.read(renameInFlightProvider)) {
    return false;
  }
  inFlight.set(true);
  try {
    await store.delete(square.id);
    if (ref.mounted) {
      ref.invalidate(savedSquaresProvider);
      // Wait for the new list, so the row is gone when this returns. A failed
      // reload is the list's own error state.
      try {
        await ref.read(savedSquaresProvider.future);
      } on Object {
        // Shown by the screen as its load error.
      }
    }
    return true;
  } on StorageException {
    // Reported to the banner by the store; nothing was changed.
    return false;
  } on Object catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'Zodiann saved squares',
        context: ErrorDescription('while deleting a saved square'),
      ),
    );
    return false;
  } finally {
    if (ref.mounted) inFlight.set(false);
  }
}
