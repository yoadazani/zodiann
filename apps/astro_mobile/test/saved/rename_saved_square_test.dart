// ZOD-DAT-003: the rename flow behind the Saved squares row's Save button.
import 'dart:async';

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

final DateTime _now = DateTime.utc(2026, 12, 22, 8, 30);

ProviderContainer _container(FakeSquareStore? store, {DateTime? now}) {
  final c = ProviderContainer(
    overrides: [
      squareStoreProvider.overrideWithValue(store),
      squareClockProvider.overrideWithValue(() => now ?? _now),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  late FakeSquareStore store;
  late SquareConfig square;

  setUp(() {
    square = fakeSquare('Old name', mode: SquareMode.dates, size: 15, day: 3);
    store = FakeSquareStore([square, fakeSquare('Other', day: 2)]);
  });

  test(
    'saves the trimmed name with updatedAt = now and refreshes the list',
    () async {
      final c = _container(store);
      final sub = c.listen(savedSquaresProvider, (_, _) {});
      await c.read(savedSquaresProvider.future);
      final reads = store.listCalls;

      final ok = await c.read(renameSavedSquareProvider)(square, '  Spring  ');

      expect(ok, isTrue);
      expect(store.saved, hasLength(1));
      expect(store.saved.single, square.renamed('Spring', _now));
      expect(store.saved.single.id, square.id);
      expect(store.saved.single.createdAt, square.createdAt);
      // The flow waited for the reload: the list is already read again.
      expect(store.listCalls, greaterThan(reads));
      sub.close();
    },
  );

  test(
    'an unchanged trimmed name writes nothing and closes the edit',
    () async {
      final c = _container(store);
      final ok = await c.read(renameSavedSquareProvider)(square, ' Old name ');
      expect(ok, isTrue);
      expect(store.saved, isEmpty);
    },
  );

  test('a rename refused at the cap (the row was deleted meanwhile) stays '
      'open, is not reported and writes nothing', () async {
    // 100 other squares are stored and `square` is no longer one of them.
    final full = FakeSquareStore([
      for (var i = 0; i < maxSavedSquares; i++) fakeSquare('Other $i'),
    ]);
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    final c = _container(full);
    final ok = await c.read(renameSavedSquareProvider)(square, 'Spring');

    expect(ok, isFalse);
    expect(reported, isEmpty);
    expect(full.saved, isEmpty);
    expect(c.read(renameInFlightProvider), isFalse);
  });

  test('a blank name stays open and writes nothing', () async {
    final c = _container(store);
    final rename = c.read(renameSavedSquareProvider);
    expect(await rename(square, ''), isFalse);
    expect(await rename(square, '   '), isFalse);
    expect(store.saved, isEmpty);
  });

  test('a StorageException stays open and is not rethrown', () async {
    store.saveFailure = StorageException(
      StorageFailureKind.unavailable,
      'down',
    );
    final c = _container(store);
    expect(await c.read(renameSavedSquareProvider)(square, 'New'), isFalse);
    expect(c.read(renameInFlightProvider), isFalse);
  });

  test('another error is reported and stays open', () async {
    store.saveError = StateError('bug');
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
    final c = _container(store);

    expect(await c.read(renameSavedSquareProvider)(square, 'New'), isFalse);

    expect(reported.single.exception, isA<StateError>());
    expect(c.read(renameInFlightProvider), isFalse);
  });

  test('no store bound stays open', () async {
    final c = _container(null);
    expect(await c.read(renameSavedSquareProvider)(square, 'New'), isFalse);
  });

  test(
    'a clock before updatedAt keeps updatedAt (never goes backwards)',
    () async {
      final c = _container(store, now: DateTime.utc(2025));
      expect(await c.read(renameSavedSquareProvider)(square, 'New'), isTrue);
      expect(store.saved.single.updatedAt, square.updatedAt);
    },
  );

  test('a second rename while one is in flight is refused', () async {
    final gate = Completer<void>();
    store.saveGate = gate;
    final c = _container(store);
    final rename = c.read(renameSavedSquareProvider);

    final first = rename(square, 'One');
    await Future<void>.delayed(Duration.zero);
    expect(c.read(renameInFlightProvider), isTrue);
    expect(await rename(square, 'Two'), isFalse);

    gate.complete();
    expect(await first, isTrue);
    expect(store.saved.map((s) => s.name), ['One']);
    expect(c.read(renameInFlightProvider), isFalse);
  });
}
