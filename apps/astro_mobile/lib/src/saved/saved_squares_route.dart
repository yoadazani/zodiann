import 'package:feature_square/feature_square.dart' show squareStateProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation/app_route.dart';
import '../storage/square_store_provider.dart';
import 'delete_saved_square.dart';
import 'rename_saved_square.dart';
import 'save_current_square.dart';
import 'saved_squares_screen.dart';

/// The Saved squares route: the screen with its Save button wired to the save
/// flow (ZOD-DAT-002), each row's Open to the Square screen (ZOD-DAT-005), the
/// inline rename to the rename flow (ZOD-DAT-003) and each row's delete to the
/// delete flow (ZOD-DAT-004).
///
/// Save, rename and delete are disabled while no store is bound. Save is also
/// disabled while a save is in progress and delete while a rename is being
/// written. Open needs no store, since it uses the row's own square.
class SavedSquaresRoute extends ConsumerWidget {
  /// Creates the route's screen.
  const SavedSquaresRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasStore = ref.watch(squareStoreProvider) != null;
    final busy = ref.watch(saveInFlightProvider);
    final renaming = ref.watch(renameInFlightProvider);
    return SavedSquaresScreen(
      onRename: hasStore ? ref.read(renameSavedSquareProvider) : null,
      renaming: renaming,
      // The confirmation is the screen's. Off while a rename is written: the
      // rename's save is an upsert and would bring the square back.
      onDelete: hasStore && !renaming
          ? ref.read(deleteSavedSquareProvider)
          : null,
      onSave: hasStore && !busy
          ? () => ref.read(saveCurrentSquareProvider)(context)
          : null,
      // Replaces the Square screen's state with no confirmation (owner
      // decision), then shows it; the state outlives the route change.
      onOpen: (square) {
        ref.read(squareStateProvider.notifier).load(square);
        context.go(AppRoute.square.path);
      },
    );
  }
}
