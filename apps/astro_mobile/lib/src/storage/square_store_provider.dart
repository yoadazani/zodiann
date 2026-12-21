import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

/// The saved-squares store the app was started with. `null` means no store is
/// bound, which is the case until ZOD-DAT-002 (the save flow) opens the
/// database; "Delete all data" (ZOD-DAT-010) deletes the saved squares through
/// it when one is bound and skips them when not.
///
/// **App-level, not a feature contract:** feature packages never import the app
/// layer. **ZOD-DAT-002 binds it** with
/// `openSquareStore(file, reporter: <the app's StorageFailureReporter>)`; the
/// reporter is required so the store's own failures reach the storage banner
/// (ZOD-NFR-014).
final Provider<SquareStore?> squareStoreProvider = Provider<SquareStore?>(
  (ref) => null,
);
