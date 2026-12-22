import 'package:feature_square/feature_square.dart' show squareStateProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation/app_route.dart';
import '../storage/square_store_provider.dart';
import 'rename_saved_square.dart';
import 'save_current_square.dart';
import 'saved_squares_screen.dart';

/// The Saved squares route: the screen with its Save button wired to the save
/// flow (ZOD-DAT-002), each row's Open to the Square screen (ZOD-DAT-005) and
/// the inline rename to the rename flow (ZOD-DAT-003). Save and rename are
/// disabled while no store is bound (Save also while a save is in progress);
/// Open needs neither, since it uses the row's own square.
class SavedSquaresRoute extends ConsumerWidget {
  /// Creates the route's screen.
  const SavedSquaresRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasStore = ref.watch(squareStoreProvider) != null;
    final busy = ref.watch(saveInFlightProvider);
    return SavedSquaresScreen(
      onRename: hasStore ? ref.read(renameSavedSquareProvider) : null,
      renaming: ref.watch(renameInFlightProvider),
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
