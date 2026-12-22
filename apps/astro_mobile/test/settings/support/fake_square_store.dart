// Test only (ZOD-DAT-010): a saved-squares store that keeps its list in memory,
// counts `deleteAll` calls and can be told to fail.
import 'package:gann_core/gann_core.dart' show SquareConfig;
import 'package:shared_storage/shared_storage.dart';

class FakeSquareStore implements SquareStore {
  FakeSquareStore(Iterable<SquareConfig> initial) : items = [...initial];
  final List<SquareConfig> items;
  int deleteAllCalls = 0;
  Object? deleteAllError;

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    if (deleteAllError != null) throw deleteAllError!;
    items.clear();
  }

  @override
  Future<List<SquareConfig>> list() async => [...items];
  @override
  Future<int> count() async => items.length;
  @override
  Future<SquareConfig?> get(String id) async => null;
  @override
  Future<void> save(SquareConfig config) async => items.add(config);
  @override
  Future<void> addAll(List<SquareConfig> configs) async =>
      items.addAll(configs);
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> close() async {}
}
