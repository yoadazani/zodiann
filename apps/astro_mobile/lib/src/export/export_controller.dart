import 'dart:async';

import 'package:astro_core/astro_core.dart' show CrossingQuerySuccess;
import 'package:feature_square/feature_square.dart'
    show
        squareClockProvider,
        squareConfigFromState,
        squareStateProvider,
        squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show
        WheelCrossingExportFormat,
        crossingExportTable,
        crossingQueryFor,
        wheelCrossingSearchProvider,
        wheelStateProvider,
        wheelTimeZoneProvider;

import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, SquareMode, localWallClock;
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show
        CellListText,
        CrossingExportFormat,
        CrossingTable,
        SquareSheetInput,
        buildCellListCsvBytes,
        buildCrossingTableBytes,
        buildExportBytes,
        ExportImageTheme,
        ImageExportFormat,
        cellListCsvFileName,
        crossingExportFileName,
        exportFileName,
        squareImageFileName,
        wheelImageFileName;
import 'package:shared_ui/shared_ui.dart';

import '../toast/toast.dart';
import 'export_delivery.dart';
import 'export_failure.dart';
import 'image/image_export_renderer.dart';
import 'xlsx_export_text.dart';

/// Builds the `.xlsx` bytes of [input], with the sheet texts, names and
/// direction of [text] (ZOD-XLS-016). The default is `buildExportBytes`, which
/// runs the build on a background isolate (ARCH-1); tests override it.
typedef ExportBuilder = Future<Uint8List> Function(
  SquareSheetInput input, {
  required DateTime exportedAt,
  required XlsxExportText text,
});

/// The app's [ExportBuilder].
final Provider<ExportBuilder> exportBuilderProvider = Provider<ExportBuilder>(
  (ref) =>
      (input, {required exportedAt, required text}) => buildExportBytes(
        input,
        exportedAt: exportedAt,
        squareText: text.squareText,
        cellListText: text.cellListText,
        detailsText: text.detailsText,
        squareSheetName: text.squareSheetName,
        cellListSheetName: text.cellListSheetName,
        detailsSheetName: text.detailsSheetName,
        rightToLeft: text.rightToLeft,
      ),
);

/// Builds the file of [table] in [format] on a background isolate. The default
/// is `buildCrossingTableBytes`; tests override it.
typedef CrossingTableBuilder = Future<Uint8List> Function(
  CrossingTable table,
  CrossingExportFormat format, {
  required String sheetName,
  bool rightToLeft,
});

/// The app's [CrossingTableBuilder] (ZOD-XLS-013).
final Provider<CrossingTableBuilder> crossingTableBuilderProvider =
    Provider<CrossingTableBuilder>((ref) => buildCrossingTableBytes);

/// Builds the `.csv` bytes of the cell list of [input], with the headers and
/// labels of [text] (ZOD-XLS-016). The default is `buildCellListCsvBytes`,
/// which runs on a background isolate (ARCH-1); tests override it.
typedef CellListCsvBuilder = Future<Uint8List> Function(
  SquareSheetInput input, {
  required CellListText text,
});

/// The app's [CellListCsvBuilder] (ZOD-XLS-014).
final Provider<CellListCsvBuilder> cellListCsvBuilderProvider =
    Provider<CellListCsvBuilder>((ref) => buildCellListCsvBytes);

/// The Export buttons' export (ZOD-XLS-010, ZOD-XLS-013; EX-6). The state is
/// `true` while an export runs, which is what disables both buttons: the
/// Square screen's and the degree-crossings panel's. One export runs at a time.
///
/// [run] snapshots the Square screen's state, builds the file on a background
/// isolate, hands it to the [ExportDelivery] seam, and shows one toast that
/// goes through preparing (an indeterminate bar: the build reports no
/// fraction), then saved with a Share action, canceled, or an error with its
/// cause and remedy. The build itself cannot be stopped, and nothing here
/// pretends it can: the canceled state is the user closing the save step.
///
/// [runCrossings] is the same flow for the degree-crossings table: it runs the
/// filter applied at the tap as a full query (no 2,500-row cap), turns the rows
/// into text and builds an `.xlsx` or `.csv`. Its query and file build run off
/// the UI isolate; the text of the rows is made here (D12 of the plan).
///
/// [runCellListCsv] exports the Square screen's cell list alone as a `.csv`
/// (ZOD-XLS-014), from the same snapshot of the screen as [run] and with the
/// same toast flow; the Square screen's Export action offers both in a menu.
final NotifierProvider<ExportController, bool> exportControllerProvider =
    NotifierProvider<ExportController, bool>(ExportController.new);

/// See [exportControllerProvider].
class ExportController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Runs one export, with the toast texts of [l] (taken now: a change of
  /// language during the export leaves this export's texts as they were).
  ///
  /// Does nothing while another export runs. Never throws: every failure ends
  /// as the error toast, and an unexpected one is also reported.
  ///
  /// Everything the run needs is read before the first `await`, and afterwards
  /// only those objects and [Ref.mounted] are touched, so a container disposed
  /// mid-export (a test, a hot restart) cannot make it throw.
  Future<void> run(ZodiannLocalizations l) =>
      _runJob(l, 'while exporting the square', () {
        final snapshot = _squareSnapshot();
        final builder = ref.read(exportBuilderProvider);
        // The texts are taken here, before the first await: the file is in the
        // language of the tap.
        final text = exportTextFor(l);
        return _ExportJob(
          exportFileName(snapshot.mode, snapshot.size),
          () => builder(
            snapshot.input,
            exportedAt: localWallClock(snapshot.nowUtc, snapshot.zone),
            text: text,
          ),
        );
      });

  /// Exports the cell list of the Square screen alone as a `.csv` (ZOD-XLS-014):
  /// the Excel Cell list's columns as static values. Same guarantees as [run],
  /// and the same refusals (an input the Excel file cannot hold ends as the
  /// "unsupported" error toast).
  Future<void> runCellListCsv(ZodiannLocalizations l) =>
      _runJob(l, 'while exporting the cell list', () {
        final snapshot = _squareSnapshot();
        final builder = ref.read(cellListCsvBuilderProvider);
        final text = exportTextFor(l).cellListText;
        return _ExportJob(
          cellListCsvFileName(snapshot.mode, snapshot.size),
          () => builder(snapshot.input, text: text),
        );
      });

  /// Exports an image of [target]'s main panel as a PNG or a one-page PDF,
  /// drawn in [theme] whatever theme the app shows (ZOD-XLS-015). Same
  /// guarantees as [run]. The image is rendered by the [imageRendererProvider]
  /// from the state read now; a render that fails ends as the "unexpected"
  /// error toast and saves nothing.
  Future<void> runImage(
    ZodiannLocalizations l,
    ImageExportTarget target,
    ExportImageTheme theme,
    ImageExportFormat format,
  ) async {
    final locale = Locale(l.localeName);
    if (state) return;
    // The language data loads before anything of the screen's state is read:
    // the file name below and the render's own reads then happen in one
    // synchronous step, so both describe the same state.
    Object? loadError;
    StackTrace? loadStack;
    try {
      await ref.read(imagePreloadProvider)(locale);
    } on Object catch (error, stack) {
      loadError = error;
      loadStack = stack;
    }
    if (!ref.mounted) return;
    return _runJob(l, 'while exporting the screen image', () {
      if (loadError != null) {
        Error.throwWithStackTrace(loadError, loadStack!);
      }
      final renderer = ref.read(imageRendererProvider);
      final container = ref.container;
      final view = PlatformDispatcher.instance.views.first;
      final name = switch (target) {
        ImageExportTarget.wheel => wheelImageFileName(
          localWallClock(
            ref.read(wheelStateProvider).moment,
            ref.read(wheelTimeZoneProvider),
          ),
          theme,
          format,
        ),
        ImageExportTarget.square => () {
          final square = ref.read(squareStateProvider);
          return squareImageFileName(square.mode, square.size, theme, format);
        }(),
      };
      return _ExportJob(
        name,
        () => renderer(
          target: target,
          theme: theme,
          format: format,
          container: container,
          locale: locale,
          view: view,
        ),
      );
    });
  }

  /// What both Square exports read before their first `await`: the screen's
  /// state as the file's input, in the device zone, at the clock's "now".
  /// Throws what [SquareSheetInput.fromConfig] throws.
  _SquareSnapshot _squareSnapshot() {
    final square = ref.read(squareStateProvider);
    final zone = ref.read(squareTimeZoneProvider);
    final nowUtc = ref.read(squareClockProvider)();
    final input = SquareSheetInput.fromConfig(
      squareConfigFromState(
        square,
        id: 'export',
        name: exportFileName(square.mode, square.size),
        nowUtc: nowUtc,
      ),
      zone: zone,
    );
    return (
      input: input,
      mode: square.mode,
      size: square.size,
      zone: zone,
      nowUtc: nowUtc,
    );
  }

  /// Exports the degree-crossings table in [format]: every crossing of the
  /// filter applied now, with the texts of [l]. Same guarantees as [run].
  ///
  /// A query that is rejected, fails or finds nothing (the filter changed
  /// under the button) ends as the "unexpected" error toast and is reported.
  Future<void> runCrossings(
    ZodiannLocalizations l,
    WheelCrossingExportFormat format,
  ) => _runJob(l, 'while exporting the degree crossings', () {
    final filter = ref.read(wheelStateProvider).crossingFilter;
    final zone = ref.read(wheelTimeZoneProvider);
    final search = ref.read(wheelCrossingSearchProvider);
    final builder = ref.read(crossingTableBuilderProvider);
    final fileFormat = switch (format) {
      WheelCrossingExportFormat.xlsx => CrossingExportFormat.xlsx,
      WheelCrossingExportFormat.csv => CrossingExportFormat.csv,
    };
    final hebrew = l.localeName.startsWith('he');
    final query = crossingQueryFor(filter, zone, allRows: true);
    final name = crossingExportFileName(filter.from, filter.to, fileFormat);
    return _ExportJob(name, () async {
      final answer = await search(query, (_) {}).result;
      if (answer is! CrossingQuerySuccess || answer.rows.isEmpty) {
        throw StateError('The crossing query gave no rows to export: $answer');
      }
      final text = crossingExportTable(
        answer.rows,
        l,
        zone,
        hebrew: hebrew,
        isoDate: fileFormat == CrossingExportFormat.csv,
      );
      return builder(
        CrossingTable(headers: text.headers, rows: text.rows),
        fileFormat,
        sheetName: l.crossingsExportSheetName,
        rightToLeft: hebrew,
      );
    });
  });

  /// The flow both exports share: [prepare] reads everything the export needs
  /// (before the first `await`) and names the file; the toast, the build, the
  /// save and the errors are the same for both. [context] says what was being
  /// exported when an unexpected error is reported.
  Future<void> _runJob(
    ZodiannLocalizations l,
    String context,
    _ExportJob Function() prepare,
  ) async {
    if (state) return;
    state = true;
    ZodiannToastHandle? handle;
    var ended = false;
    try {
      final toast = ref.read(toastControllerProvider);
      final delivery = ref.read(exportDeliveryProvider);
      final job = prepare();
      final name = job.name;
      final h = handle = toast.show(
        ZodiannToastSpec.preparingIndeterminate(
          message: l.exportPreparing(name),
        ),
      );
      final bytes = await job.build();
      if (!ref.mounted) {
        // The app is gone (its toast layer with it): hand nothing to the save
        // step, which would leave a file nobody can offer.
        ended = true;
        return;
      }
      final file = ExportFile(name: name, bytes: bytes);
      final saved = await delivery.save(file);
      switch (saved) {
        case ExportSaveOutcome.saved:
          h.update(
            ZodiannToastSpec.saved(
              message: l.exportSaved(name),
              shareLabel: l.exportShare,
              onShare: () => unawaited(_share(delivery, file, h, context)),
              dismissLabel: l.toastDismiss,
            ),
          );
        case ExportSaveOutcome.canceled:
          h.update(
            ZodiannToastSpec.canceled(
              message: l.exportCanceled,
              dismissLabel: l.toastDismiss,
            ),
          );
      }
      ended = true;
    } on Object catch (error, stack) {
      final failure = exportFailureOf(error);
      if (failure == ExportFailure.unexpected) _report(error, stack, context);
      try {
        _showError(handle, l, failure);
        ended = true;
      } on Object {
        // The finally below ends the toast with the last resort.
      }
    } finally {
      if (!ended) {
        // A throw inside the success handling (such as a text lookup) left the
        // preparing toast on screen, and its user cannot dismiss it.
        try {
          _showError(handle, l, ExportFailure.unexpected);
        } on Object {
          handle?.dismiss();
        }
      }
      if (ref.mounted) state = false;
    }
  }

  /// Offers [file] to the share sheet. A dismissed sheet is not an error (EX-7):
  /// the action is armed again so the user can share once more.
  Future<void> _share(
    ExportDelivery delivery,
    ExportFile file,
    ZodiannToastHandle handle,
    String context,
  ) async {
    try {
      final outcome = await delivery.share(file);
      if (outcome == ExportShareOutcome.dismissed) handle.rearmAction();
    } on Object catch (error, stack) {
      _report(error, stack, context);
      handle.rearmAction();
    }
  }

  void _showError(
    ZodiannToastHandle? handle,
    ZodiannLocalizations l,
    ExportFailure failure,
  ) {
    final message = switch (failure) {
      ExportFailure.storageFull => l.exportErrorStorage,
      ExportFailure.anchorBeforeExcelStart => l.exportErrorAnchorBefore1900,
      ExportFailure.unsupported => l.exportErrorUnsupported,
      ExportFailure.unexpected => l.exportErrorUnexpected,
    };
    final spec = ZodiannToastSpec.error(
      message: message,
      dismissLabel: l.toastDismiss,
    );
    // No handle: the failure came before the toast was shown (the input could
    // not be built), so there is no preparing toast to replace.
    if (handle == null) {
      ref.read(toastControllerProvider).show(spec);
    } else {
      handle.update(spec);
    }
  }

  void _report(Object error, StackTrace stack, String context) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Zodiann export',
          context: ErrorDescription(context),
        ),
      );
}

/// What an export needs: the file's [name] and how to build its bytes.
final class _ExportJob {
  const _ExportJob(this.name, this.build);

  final String name;
  final Future<Uint8List> Function() build;
}

/// What the Square exports read from the screen: the file's [input], the
/// state's [mode] and [size] (for the file name), the device [zone] and the
/// clock's [nowUtc].
typedef _SquareSnapshot = ({
  SquareSheetInput input,
  SquareMode mode,
  int size,
  LocalTimeZone zone,
  DateTime nowUtc,
});
