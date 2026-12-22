// ZOD-DAT-001: reading the saved squares.
import 'package:astro_mobile/src/saved/saved_squares_provider.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';

import 'fake_square_store.dart';

void main() {
  test('the cap is 100 (DATA-2)', () => expect(savedSquaresCap, 100));

  test('no store bound gives an empty list', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.listen(savedSquaresProvider, (_, _) {});
    expect(await c.read(savedSquaresProvider.future), isEmpty);
  });

  test('a store gives its squares in its own order', () async {
    final store = FakeSquareStore([
      for (final n in ['c', 'a', 'b']) fakeSquare(n),
    ]);
    final c = ProviderContainer(
      overrides: [squareStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    c.listen(savedSquaresProvider, (_, _) {});
    final list = await c.read(savedSquaresProvider.future);
    expect([for (final s in list) s.name], ['c', 'a', 'b']);
  });

  test('a storage failure is an error', () async {
    final store = FakeSquareStore(const [])
      ..failure = StorageException(StorageFailureKind.unavailable, 'x');
    final c = ProviderContainer(
      overrides: [squareStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    c.listen(savedSquaresProvider, (_, _) {});
    await expectLater(
      c.read(savedSquaresProvider.future),
      throwsA(isA<StorageException>()),
    );
  });

  test('a new listener reads the store again', () async {
    final store = FakeSquareStore([fakeSquare('a')]);
    final c = ProviderContainer(
      overrides: [squareStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    final first = c.listen(savedSquaresProvider, (_, _) {});
    await c.read(savedSquaresProvider.future);
    first.close();
    await Future<void>.delayed(Duration.zero);
    c.listen(savedSquaresProvider, (_, _) {});
    await c.read(savedSquaresProvider.future);
    expect(store.listCalls, 2);
  });
}
