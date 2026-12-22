// ZOD-DAT-001: an in-memory SquareStore for the Saved squares tests.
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
  FakeSquareStore(this.squares);

  final List<SquareConfig> squares;

  /// Thrown by `list()` while set.
  StorageException? failure;

  /// Thrown by `save()` while set.
  StorageException? saveFailure;

  /// Every config passed to a successful `save()`, in order.
  final List<SquareConfig> saved = [];

  int listCalls = 0;

  @override
  Future<List<SquareConfig>> list() async {
    listCalls++;
    final f = failure;
    if (f != null) throw f;
    return List.of(squares);
  }

  @override
  Future<SquareConfig?> get(String id) async => null;

  @override
  Future<void> save(SquareConfig config) async {
    final f = saveFailure;
    if (f != null) throw f;
    squares.removeWhere((s) => s.id == config.id);
    squares.insert(0, config);
    saved.add(config);
  }

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> deleteAll() async {}

  @override
  Future<void> close() async {}
}
