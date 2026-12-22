import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_storage/shared_storage.dart';

import '../storage/square_store_provider.dart';

/// The most squares a user can keep (DATA-2). The storage layer enforces it
/// ([maxSavedSquares]; `SquareStore.save` refuses a new square beyond it); the
/// Saved squares screen shows it in the counter and the save flow shows the
/// message.
const int savedSquaresCap = maxSavedSquares;

/// The saved squares, in the store's order (newest first).
///
/// Empty while no store is bound (`squareStoreProvider` is `null` when the
/// database could not be opened). A `StorageException` from the store is the provider's error;
/// the store has already reported it to the storage banner. It does not retry
/// by itself (Riverpod 3 would, keeping the screen in "loading"): the screen
/// offers "Try again". `autoDispose`, so
/// each visit to the screen reads the store again (so a save, a delete or
/// "Delete all data" needs no extra wiring); invalidate it to read again now.
final FutureProvider<List<SquareConfig>> savedSquaresProvider =
    FutureProvider.autoDispose<List<SquareConfig>>(retry: (_, _) => null, (
      ref,
    ) async {
      final store = ref.watch(squareStoreProvider);
      if (store == null) return const [];
      return store.list();
    });

/// How many squares are stored (ZOD-DAT-006): the store's true count, which
/// includes a damaged row the list skips, so it can exceed the list's length.
///
/// It waits for [savedSquaresProvider] and watches it, so every invalidation
/// of the list (a save, a rename, a delete) reads the count again. `autoDispose`
/// like the list, so each visit starts fresh (after "Delete all data" too).
/// `0` while no store is bound. A `StorageException` is the provider's error;
/// the screen hides the counter then.
final FutureProvider<int> savedSquaresCountProvider =
    FutureProvider.autoDispose<int>(retry: (_, _) => null, (ref) async {
      await ref.watch(savedSquaresProvider.future);
      final store = ref.watch(squareStoreProvider);
      return store == null ? 0 : store.count();
    });
