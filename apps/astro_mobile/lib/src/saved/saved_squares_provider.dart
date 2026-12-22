import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart';

import '../storage/square_store_provider.dart';

/// The most squares a user can keep (DATA-2). The Saved squares screen shows
/// it in the counter; enforcing it is the save flow's and the storage layer's
/// job (ZOD-DAT-002 checks it before a save; ZOD-DAT-006 moves it into storage).
const int savedSquaresCap = 100;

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
