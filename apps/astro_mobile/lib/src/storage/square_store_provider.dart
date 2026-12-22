import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

/// The saved-squares store the app was started with (ZOD-DAT-002). `null`
/// means no store is bound: the database could not be opened (the storage
/// banner then says why) or the app runs without one (tests). The Save button
/// is disabled while it is `null`; "Delete all data" (ZOD-DAT-010) deletes the
/// saved squares through it when one is bound and skips them when not.
///
/// **App-level, not a feature contract:** feature packages never import the app
/// layer. `startZodiann` binds it through `bootstrapOverrides(squareStore:)`
/// with the store opened by `openProductionSquareStore`, which reports the
/// store's own failures to the storage banner (ZOD-NFR-014).
final Provider<SquareStore?> squareStoreProvider = Provider<SquareStore?>(
  (ref) => null,
);
