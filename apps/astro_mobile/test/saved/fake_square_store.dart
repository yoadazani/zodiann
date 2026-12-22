// ZOD-DAT-001: an in-memory SquareStore for the Saved squares tests.
import 'dart:async';

import 'package:gann_core/gann_core.dart';
import 'package:shared_storage/shared_storage.dart';

/// A square named [name] (Dates mode, 9×9), updated on [day] of January 2026.
SquareConfig fakeSquare(
  String name, {
  SquareMode mode = SquareMode.numbers,
  int size = 9,
  int day = 1,
}) => SquareConfig(
  id: name,
  name: name,
  mode: mode,
  anchor: mode == SquareMode.numbers
      ? null
      : OffsetDateTime(DateTime.utc(2026, 1, day), 0),
  size: size,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026, 1, day),
);

class FakeSquareStore implements SquareStore {
  /// [orderLikeStore] makes `list()` sort like the real store (newest
  /// `updatedAt` first, then by id) instead of returning the list as held.
  FakeSquareStore(this.squares, {this.orderLikeStore = false});

  final bool orderLikeStore;

  final List<SquareConfig> squares;

  /// Thrown by `list()` while set.
  StorageException? failure;

  /// Thrown by `save()` while set.
  StorageException? saveFailure;

  /// Thrown by `save()` while set, whatever it is (a non-storage error).
  Object? saveError;

  /// While set, `save()` waits for it before writing.
  Completer<void>? saveGate;

  /// Thrown by `delete()` while set.
  StorageException? deleteFailure;

  /// Thrown by `delete()` while set, whatever it is (a non-storage error).
  Object? deleteError;

  /// While set, `delete()` waits for it before removing.
  Completer<void>? deleteGate;

  /// Every id passed to a successful `delete()`, in order.
  final List<String> deleted = [];

  /// Every config passed to a successful `save()`, in order.
  final List<SquareConfig> saved = [];

  int listCalls = 0;

  /// How many rows `list()` cannot read (damaged): they count toward `count()`
  /// and the cap but are not listed.
  int unreadable = 0;

  /// Thrown by `count()` while set (and by nothing else).
  StorageException? countFailure;

  int countCalls = 0;

  /// While set, `count()` waits for it before answering.
  Completer<void>? countGate;

  @override
  Future<List<SquareConfig>> list() async {
    listCalls++;
    final f = failure;
    if (f != null) throw f;
    final out = List.of(squares);
    if (orderLikeStore) {
      out.sort((a, b) {
        final byTime = b.updatedAt.compareTo(a.updatedAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    }
    return out;
  }

  @override
  Future<int> count() async {
    countCalls++;
    final gate = countGate;
    if (gate != null) await gate.future;
    final f = countFailure;
    if (f != null) throw f;
    return squares.length + unreadable;
  }

  @override
  Future<SquareConfig?> get(String id) async => null;

  @override
  Future<void> save(SquareConfig config) async {
    final gate = saveGate;
    if (gate != null) await gate.future;
    final e = saveError;
    if (e != null) throw e;
    final f = saveFailure;
    if (f != null) throw f;
    final isNew = !squares.any((s) => s.id == config.id);
    if (isNew && squares.length + unreadable >= maxSavedSquares) {
      throw const SavedSquaresFullException();
    }
    squares.removeWhere((s) => s.id == config.id);
    squares.insert(0, config);
    saved.add(config);
  }

  /// Ids of rows that cannot be read: not listed, but they still clash.
  final Set<String> unreadableIds = {};

  /// Thrown by `addAll()` while set (a storage or other error).
  Object? addAllError;

  /// Thrown by `addAll()` once, before it checks anything (a race: another
  /// writer filled the store between `pick` and `apply`).
  Object? addAllErrorOnce;

  /// Thrown by `addAll()` after the squares were stored: the outcome a caller
  /// cannot tell from a failure before them (a commit followed by an error).
  Object? addAllErrorAfterStoring;

  /// While set, `addAll()` waits for it first.
  Completer<void>? addAllGate;

  /// How many times `deleteAll()` ran.
  int deleteAllCalls = 0;

  /// Every list passed to a successful `addAll()`.
  final List<List<SquareConfig>> added = [];

  @override
  Future<void> addAll(List<SquareConfig> configs) async {
    final gate = addAllGate;
    if (gate != null) await gate.future;
    final once = addAllErrorOnce;
    if (once != null) {
      addAllErrorOnce = null;
      throw once;
    }
    final e = addAllError;
    if (e != null) throw e;
    if (squares.length + unreadable + configs.length > maxSavedSquares) {
      throw const SavedSquaresFullException();
    }
    final have = {...squares.map((s) => s.id), ...unreadableIds};
    final seen = <String>{};
    final clash = <String>{
      for (final c in configs)
        if (have.contains(c.id) || !seen.add(c.id)) c.id,
    };
    if (clash.isNotEmpty) throw DuplicateSquareIdException(clash);
    squares.insertAll(0, configs);
    added.add(configs);
    final after = addAllErrorAfterStoring;
    if (after != null) throw after;
  }

  @override
  Future<void> delete(String id) async {
    final gate = deleteGate;
    if (gate != null) await gate.future;
    final e = deleteError;
    if (e != null) throw e;
    final f = deleteFailure;
    if (f != null) throw f;
    squares.removeWhere((s) => s.id == id);
    deleted.add(id);
  }

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    squares.clear();
  }

  @override
  Future<void> close() async {}
}
