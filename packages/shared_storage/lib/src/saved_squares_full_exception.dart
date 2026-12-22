import 'square_store.dart';

/// Thrown by [SquareStore.save] when a new square would be the one after the
/// [maxSavedSquares]th (DATA-2).
///
/// This is not a storage failure: nothing is broken, so it is not a
/// `StorageException` and is never reported to the storage banner. The caller
/// shows its own message.
final class SavedSquaresFullException implements Exception {
  /// Creates the refusal for a store that already holds [maxSavedSquares].
  const SavedSquaresFullException();

  @override
  String toString() =>
      'SavedSquaresFullException: $maxSavedSquares squares are already saved';
}
