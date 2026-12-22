import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../storage/square_store_provider.dart';
import 'save_current_square.dart';
import 'saved_squares_screen.dart';

/// The Saved squares route: the screen with its Save button wired to the save
/// flow (ZOD-DAT-002). Save is disabled while no store is bound or a save is in
/// progress.
class SavedSquaresRoute extends ConsumerWidget {
  /// Creates the route's screen.
  const SavedSquaresRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasStore = ref.watch(squareStoreProvider) != null;
    final busy = ref.watch(saveInFlightProvider);
    return SavedSquaresScreen(
      onSave: hasStore && !busy
          ? () => ref.read(saveCurrentSquareProvider)(context)
          : null,
    );
  }
}
