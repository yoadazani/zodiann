import 'dart:math' show Random;

import 'package:feature_square/feature_square.dart'
    show
        SquareState,
        squareClockProvider,
        squareConfigFromState,
        squareStateProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../storage/square_store_provider.dart';
import 'save_square_dialog.dart';
import 'saved_squares_provider.dart';

/// Whether a save is in progress, from the press of "Save current square" to
/// the end of the flow. The button is disabled meanwhile, so a second press
/// cannot stack a second dialog (the dialog has no re-entry guard).
final NotifierProvider<SaveInFlight, bool> saveInFlightProvider =
    NotifierProvider<SaveInFlight, bool>(SaveInFlight.new);

/// The state of [saveInFlightProvider].
class SaveInFlight extends Notifier<bool> {
  @override
  bool build() => false;

  /// Sets whether a save is in progress.
  void set(bool value) => state = value;
}

/// A new square id: 128 random bits in hex. Tests override it.
final Provider<String Function()> squareIdGeneratorProvider =
    Provider<String Function()>((ref) => _randomId);

String _randomId() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// The suggested name for [state]: the mode, then the anchor's date (Dates) or
/// date and time (Date and time) on its own wall clock, or the size (Numbers).
/// The date is in the language and English date order in force when it is saved,
/// as the Square screen's anchor field shows it, and stays so afterwards: the name
/// is stored, editable text (ZOD-L10-010).
String defaultSquareName(
  SquareState state,
  ZodiannLocalizations l, {
  required DateFormatRule rule,
}) => switch (state.mode) {
  SquareMode.numbers => '${l.squareModeNumbers} ${l.savedSizeMeta(state.size)}',
  SquareMode.dates =>
    '${l.squareModeDates} ${rule.formatDate(state.anchor.wallClock)}',
  SquareMode.datetime =>
    '${l.squareModeDateTime} ${rule.formatDateTime(state.anchor.wallClock)}',
};

/// What pressing "Save current square" does (ZOD-DAT-002; DATA-2, UC10).
///
/// Reads the stored count; with [savedSquaresCap] or more it shows a message and
/// stops. Otherwise it asks for a name (pre-filled by [defaultSquareName]) and
/// saves the Square screen's state as a new square. The list and its counter then
/// read the store again.
///
/// **The cap is the store's** (ZOD-DAT-006): the count includes a damaged row the
/// list skips, and `SquareStore.save` refuses a new square at the cap. The
/// check before the dialog only saves the user from naming a square that cannot
/// be saved; if the store refuses after the dialog (the dialog may have been
/// open a while) the same message is shown.
///
/// A `StorageException` ends the flow with nothing more shown: the store has
/// already reported it to the storage banner and changed nothing. Any other
/// error is a bug and is reported like any framework error.
final Provider<Future<void> Function(BuildContext)> saveCurrentSquareProvider =
    Provider<Future<void> Function(BuildContext)>(
      (ref) =>
          (context) => _run(ref, context),
    );

Future<void> _run(Ref ref, BuildContext context) async {
  final store = ref.read(squareStoreProvider);
  final inFlight = ref.read(saveInFlightProvider.notifier);
  if (store == null || ref.read(saveInFlightProvider)) return;
  inFlight.set(true);
  try {
    final state = ref.read(squareStateProvider);
    if (await store.count() >= savedSquaresCap) {
      if (context.mounted) await _showCap(context);
      return;
    }
    if (!context.mounted) return;
    final l = ZodiannLocalizations.of(context);
    final rule = DateFormatRule.of(context);
    final name = await showZodiannDialog<String>(
      context,
      builder: (_) => SaveSquareDialog(
        initialName: defaultSquareName(state, l, rule: rule),
      ),
    );
    if (name == null) return;
    await store.save(
      squareConfigFromState(
        state,
        id: ref.read(squareIdGeneratorProvider)(),
        name: name,
        nowUtc: ref.read(squareClockProvider)(),
      ),
    );
    if (ref.mounted) ref.invalidate(savedSquaresProvider);
  } on SavedSquaresFullException {
    // The store refused: the last slot went to something else while the dialog
    // was open. Nothing was written.
    if (context.mounted) await _showCap(context);
  } on StorageException {
    // Reported to the banner by the store; nothing was changed.
  } on Object catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'Zodiann saved squares',
        context: ErrorDescription('while saving the current square'),
      ),
    );
  } finally {
    if (ref.mounted) inFlight.set(false);
  }
}

Future<void> _showCap(BuildContext context) => showZodiannDialog<void>(
  context,
  builder: (dialogContext) {
    final l = ZodiannLocalizations.of(dialogContext);
    return ZodiannDialog(
      title: l.savedSaveCapTitle,
      message: l.savedSaveCapMessage(savedSquaresCap),
      actions: [
        ZodiannButton(
          label: l.savedSaveCapOk,
          variant: ZodiannButtonVariant.primary,
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    );
  },
);
