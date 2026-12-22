// ZOD-DAT-004: the delete flow behind the Saved squares row's trash button.
import 'dart:async';

import 'package:astro_mobile/src/saved/delete_saved_square.dart';
import 'package:astro_mobile/src/saved/rename_saved_square.dart';
import 'package:astro_mobile/src/saved/saved_squares_provider.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/foundation.dart' show FlutterError, FlutterErrorDetails;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_storage/shared_storage.dart';

import 'fake_square_store.dart';

ProviderContainer _container(FakeSquareStore? store) {
  final c = ProviderContainer(
    overrides: [
      squareStoreProvider.overrideWithValue(store),
      squareClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 22)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  late FakeSquareStore store;
  late SquareConfig square;

  setUp(() {
    square = fakeSquare('Spring', day: 3);
    store = FakeSquareStore([square, fakeSquare('Other', day: 2)]);
  });

  test('deletes the square and reads the list again', () async {
    final c = _container(store);
    final sub = c.listen(savedSquaresProvider, (_, _) {});
    expect(await c.read(savedSquaresProvider.future), hasLength(2));
    final reads = store.listCalls;

    final ok = await c.read(deleteSavedSquareProvider)(square);

    expect(ok, isTrue);
    expect(store.deleted, [square.id]);
    expect(store.listCalls, greaterThan(reads));
    expect((await c.read(savedSquaresProvider.future)).map((s) => s.id), [
      'Other',
    ]);
    expect(c.read(deleteInFlightProvider), isFalse);
    sub.close();
  });

  test('a square that is already gone is a success (D9)', () async {
    final c = _container(store);
    final delete = c.read(deleteSavedSquareProvider);
    expect(await delete(square), isTrue);
    expect(await delete(square), isTrue);
    expect(store.squares.map((s) => s.id), ['Other']);
  });

  test('no store bound returns false', () async {
    final c = _container(null);
    expect(await c.read(deleteSavedSquareProvider)(square), isFalse);
  });

  test('a StorageException keeps the square and is not rethrown', () async {
    store.deleteFailure = StorageException(
      StorageFailureKind.unavailable,
      'down',
    );
    final c = _container(store);
    expect(await c.read(deleteSavedSquareProvider)(square), isFalse);
    expect(store.squares, hasLength(2));
    expect(c.read(deleteInFlightProvider), isFalse);
  });

  test('another error is reported and returns false', () async {
    store.deleteError = StateError('bug');
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
    final c = _container(store);

    expect(await c.read(deleteSavedSquareProvider)(square), isFalse);

    expect(reported.single.exception, isA<StateError>());
    expect(c.read(deleteInFlightProvider), isFalse);
  });

  test('a second delete while one is in flight is refused', () async {
    final gate = Completer<void>();
    store.deleteGate = gate;
    final c = _container(store);
    final delete = c.read(deleteSavedSquareProvider);

    final first = delete(square);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(deleteInFlightProvider), isTrue);
    expect(await delete(store.squares.last), isFalse);

    gate.complete();
    expect(await first, isTrue);
    expect(store.deleted, [square.id]);
    expect(c.read(deleteInFlightProvider), isFalse);
  });

  test('refused while a rename is in flight (D7)', () async {
    final c = _container(store);
    c.read(renameInFlightProvider.notifier).set(true);
    expect(await c.read(deleteSavedSquareProvider)(square), isFalse);
    expect(store.deleted, isEmpty);
  });

  test('a rename is refused while a delete is in flight (D7)', () async {
    final gate = Completer<void>();
    store.deleteGate = gate;
    final c = _container(store);
    final deleting = c.read(deleteSavedSquareProvider)(square);
    await Future<void>.delayed(Duration.zero);

    // The upsert must not recreate the square being deleted.
    expect(await c.read(renameSavedSquareProvider)(square, 'New'), isFalse);
    expect(store.saved, isEmpty);

    gate.complete();
    expect(await deleting, isTrue);
    expect(store.squares.map((s) => s.id), ['Other']);
  });
}
