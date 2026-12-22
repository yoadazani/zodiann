import 'package:gann_core/gann_core.dart';

/// The most squares that can be stored (DATA-2). The store enforces it, so no
/// caller (the save flow, the import of ZOD-DAT-008) can exceed it.
const int maxSavedSquares = 100;

/// Storage for saved squares (DATA-1, DATA-2). Feature code depends on this
/// interface, never on drift.
///
/// Every method throws a `StorageException` when storage fails, except that
/// [save] throws a `SavedSquaresFullException` (not a storage failure) when it
/// would add a square beyond [maxSavedSquares].
abstract interface class SquareStore {
  /// Every readable saved square, newest `updatedAt` first, then by id. A row
  /// that cannot be read is skipped and reported, so one bad row never hides
  /// the others.
  Future<List<SquareConfig>> list();

  /// How many squares are stored, **including a row that cannot be read** (it
  /// still takes one of the [maxSavedSquares] slots), so it can exceed
  /// `list().length`.
  Future<int> count();

  /// The square with [id], `null` if none, or `StorageException(corrupt)` if
  /// its row cannot be read.
  Future<SquareConfig?> get(String id);

  /// Inserts [config], or replaces the square with the same id (always allowed,
  /// even at the cap). Throws `SavedSquaresFullException` and changes nothing
  /// if [config] is a new id and [maxSavedSquares] squares are stored. The check
  /// and the write are one atomic step. Nothing is changed if the write fails.
  Future<void> save(SquareConfig config);

  /// Adds every square of [configs], or none, in one atomic step (ZOD-DAT-008).
  ///
  /// Inside the step the cap is checked first: if the stored count plus
  /// `configs.length` would pass [maxSavedSquares] it throws
  /// `SavedSquaresFullException`. Then the ids: if any id is already stored in
  /// any row (even one that cannot be read) or repeats in [configs] it throws
  /// `DuplicateSquareIdException` naming them. Neither is a storage failure.
  /// Nothing is changed when it throws, and an existing square is never
  /// replaced.
  Future<void> addAll(List<SquareConfig> configs);

  /// Deletes the square with [id]; does nothing if there is none.
  Future<void> delete(String id);

  /// Deletes every saved square.
  Future<void> deleteAll();

  /// Releases the database. The store is unusable afterwards.
  Future<void> close();
}
