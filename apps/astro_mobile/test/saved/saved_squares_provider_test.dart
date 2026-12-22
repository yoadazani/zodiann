// ZOD-DAT-001: reading the saved squares.
import 'package:astro_mobile/src/saved/saved_squares_provider.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';

import 'fake_square_store.dart';

void main() {
  test('the cap is 100 (DATA-2)', () {
    expect(savedSquaresCap, 100);
    expect(savedSquaresCap, maxSavedSquares);
  });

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

  group('the true count (ZOD-DAT-006)', () {
    ProviderContainer container(FakeSquareStore? store) {
      final c = ProviderContainer(
        overrides: [squareStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('no store bound counts 0', () async {
      final c = container(null);
      c.listen(savedSquaresCountProvider, (_, _) {});
      expect(await c.read(savedSquaresCountProvider.future), 0);
    });

    test('the count is the store\'s, not the list length', () async {
      final store = FakeSquareStore([fakeSquare('a'), fakeSquare('b')])
        ..unreadable = 1;
      final c = container(store);
      c.listen(savedSquaresCountProvider, (_, _) {});
      expect(await c.read(savedSquaresCountProvider.future), 3);
      expect(await c.read(savedSquaresProvider.future), hasLength(2));
    });

    test('invalidating the list reads the count again', () async {
      final store = FakeSquareStore([fakeSquare('a')]);
      final c = container(store);
      c.listen(savedSquaresCountProvider, (_, _) {});
      expect(await c.read(savedSquaresCountProvider.future), 1);
      store.squares.add(fakeSquare('b'));
      c.invalidate(savedSquaresProvider);
      expect(await c.read(savedSquaresCountProvider.future), 2);
    });

    test('a count failure is an error, a list failure too', () async {
      final store = FakeSquareStore([fakeSquare('a')])
        ..countFailure = StorageException(StorageFailureKind.unavailable, 'x');
      final c = container(store);
      c.listen(savedSquaresCountProvider, (_, _) {});
      await expectLater(
        c.read(savedSquaresCountProvider.future),
        throwsA(isA<StorageException>()),
      );
      expect(await c.read(savedSquaresProvider.future), hasLength(1));
    });

    test(
      'a new listener reads the count again (delete all, a new visit)',
      () async {
        final store = FakeSquareStore([fakeSquare('a'), fakeSquare('b')]);
        final c = container(store);
        final first = c.listen(savedSquaresCountProvider, (_, _) {});
        expect(await c.read(savedSquaresCountProvider.future), 2);
        first.close();
        await Future<void>.delayed(Duration.zero);
        store.squares.clear();
        c.listen(savedSquaresCountProvider, (_, _) {});
        expect(await c.read(savedSquaresCountProvider.future), 0);
      },
    );
  });
}
