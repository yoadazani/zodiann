import 'dart:async' show unawaited;

import 'package:astro_core/astro_core.dart'
    show
        Crossing,
        CrossingEphemerisFailure,
        CrossingQueryFailed,
        CrossingQueryRejected,
        CrossingQueryRejectionReason,
        CrossingQuerySuccess,
        CrossingUnexplainedJump,
        CrossingUnshownReversal,
        OutOfCoveredRange,
        OutsideSupportedRange;
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../state/wheel_state.dart';
import '../time/leave_text_field.dart';
import '../time/wheel_clock.dart';
import '../time/wheel_time_format.dart';
import 'crossing_export_button.dart';
import 'crossing_export_provider.dart';
import 'crossing_filter.dart';
import 'crossing_progress_reporter.dart';
import 'crossing_row.dart';
import 'crossing_search.dart';
import 'crossing_search_provider.dart';
import 'crossing_toast_provider.dart';
import 'wheel_crossing_filters.dart';
import 'wheel_crossing_results.dart';

/// The degree-crossings panel (ZOD-WHL-021, WH-16 to WH-18, WH-20): the title
/// and the total, the filters, and the rows that match them. Needs a bounded
/// width.
///
/// The rows are computed by [wheelCrossingSearchProvider], again only when the
/// filter changes, and are kept here: they are derived and never stored. A
/// rejection or a failure is said in words, never shown as an empty table. The
/// head's Export button (ZOD-XLS-013) is shown when the app binds
/// [wheelCrossingExportProvider]; it is enabled while rows are shown and no
/// export runs, and exports every crossing of the filter applied at the tap.
///
/// Activating a row (ZOD-WHL-022, WH-19) pauses playback, shows the row's time,
/// turns the wheel to the crossed degree and scrolls the page up to the widget
/// under [wheelKey]; with reduced motion the wheel and the page jump. Create the
/// key once and put it on a widget that stays mounted inside the page's scroll
/// view (not a lazy list), or the page does not scroll. The panel's top
/// `MediaQuery` padding is taken as the height of the top bar the page scrolls
/// behind.
class WheelCrossingsPanel extends ConsumerStatefulWidget {
  /// The panel, scrolling to [wheelKey]'s widget.
  const WheelCrossingsPanel({super.key, required this.wheelKey});

  /// Names the wheel on the page.
  final GlobalKey wheelKey;

  @override
  ConsumerState<WheelCrossingsPanel> createState() =>
      _WheelCrossingsPanelState();
}

class _WheelCrossingsPanelState extends ConsumerState<WheelCrossingsPanel> {
  late final CrossingSearch _search;
  late final CrossingProgressReporter _reporter;
  int? _reportedRun;
  CrossingSearchState? _shownState;
  int? _shownRun;

  @override
  void initState() {
    super.initState();
    // The texts come from `didChangeDependencies`, before the first build and
    // long before a toast can show.
    _reporter = CrossingProgressReporter(
      toasts: ref.read(wheelToastControllerProvider),
      message: (_) => '',
      stopLabel: '',
      canceledMessage: '',
      dismissLabel: '',
      onStop: () => _search.stop(),
    );
    _search = CrossingSearch(ref.read(wheelCrossingSearchProvider))
      ..addListener(() {
        // A progress step changes only the toast: the panel draws what the
        // state is, not how far it has got.
        if (!identical(_search.state, _shownState) ||
            _search.runId != _shownRun) {
          _shownState = _search.state;
          _shownRun = _search.runId;
          setState(() {});
        }
        _syncReporter();
      });
    // Only the filter: playback changes the rest of the state continually.
    ref.listenManual(
      wheelStateProvider.select((s) => s.crossingFilter),
      (_, filter) => _search.request(
        crossingQueryFor(filter, ref.read(wheelTimeZoneProvider)),
      ),
      fireImmediately: true,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = ZodiannLocalizations.of(context);
    _reporter
      ..message = l10n.crossingsComputingToast
      ..stopLabel = l10n.crossingsStop
      ..canceledMessage = l10n.crossingsCanceled
      ..dismissLabel = l10n.toastDismiss;
  }

  /// Keeps the progress toast in step with the search (ZOD-NFR-001): one call
  /// per notification, safe to repeat.
  void _syncReporter() {
    switch (_search.state) {
      case CrossingSearchComputing():
        if (_reportedRun != _search.runId) {
          _reportedRun = _search.runId;
          _reporter.started();
        }
        _reporter.progressed(_search.progress);
      case CrossingSearchStopped():
        _reporter.canceled();
      case CrossingSearchDone() || CrossingSearchError():
        _reporter.ended();
    }
  }

  @override
  void dispose() {
    // Stops the running search, then ends its toast once the tree is torn
    // down: the toast host cannot redraw during it. A canceled toast stays.
    _search.dispose();
    _reporter.ended(afterFrame: true);
    super.dispose();
  }

  void _goTo(
    Crossing crossing, {
    required bool animate,
    required double topInset,
  }) {
    // First, so typed text is applied before the row's time and never after.
    leaveTextField();
    ref.read(wheelStateProvider.notifier)
      // Playback would move the time off the crossing at its next step.
      ..pause()
      ..goToMoment(crossingDisplayInstant(crossing))
      ..snapTo(crossing.degree.toDouble(), animate: animate);
    // After the next frame, so a height the new time changed is counted.
    WidgetsBinding.instance
      ..addPostFrameCallback(
        (_) => _scrollToWheel(animate: animate, topInset: topInset),
      )
      // A post-frame callback alone asks for no frame.
      ..scheduleFrame();
  }

  /// Puts the wheel's top just below the top bar. `Scrollable.ensureVisible`
  /// would put it behind the bar.
  void _scrollToWheel({required bool animate, required double topInset}) {
    if (!mounted) return;
    final wheel = widget.wheelKey.currentContext;
    if (wheel == null) return;
    final position = Scrollable.maybeOf(wheel)?.position;
    final box = wheel.findRenderObject();
    if (position == null || box == null) return;
    final target =
        (RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset -
                topInset)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (animate) {
      position.animateTo(
        target,
        duration: WheelController.snapDuration,
        curve: Curves.easeInOutCubic,
      );
    } else {
      position.jumpTo(target);
    }
  }

  String _outsideSupported(ZodiannLocalizations l10n) {
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    final bounds = crossingDateBounds(ref.read(wheelTimeZoneProvider));
    return l10n.rangeOutsideSupported(
      formatWallDate(bounds.first, hebrew: hebrew),
      formatWallDate(bounds.last, hebrew: hebrew),
    );
  }

  /// Why the core would not search the filter's dates. Its reason is not
  /// enough: a day the zone skipped reads as an end before its start.
  String _rejection(ZodiannLocalizations l10n) {
    final filter = ref.read(wheelStateProvider).crossingFilter;
    final problem = checkCrossingDates(
      filter.from,
      filter.to,
      ref.read(wheelTimeZoneProvider),
    );
    return problem == CrossingQueryRejectionReason.outsideSupportedRange
        ? _outsideSupported(l10n)
        : l10n.crossingsDatesNotSearchable;
  }

  /// The head's Export button, or null when no export is bound.
  Widget? _exportButton(ZodiannLocalizations l10n, {required bool enabled}) {
    final export = ref.watch(wheelCrossingExportProvider);
    if (export == null) return null;
    final busy = ref.watch(export.busy);
    return CrossingExportButton(
      onChosen: enabled && !busy
          ? (format) => unawaited(export.run(format, l10n))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ZodiannLocalizations.of(context);
    // Android's "Remove animations" and iOS's "Reduce Motion" are two flags.
    final animate =
        !(MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.reduceMotionOf(context));
    final topInset = MediaQuery.paddingOf(context).top;
    String? counter;
    Widget? rows;
    var canExport = false;
    var stopped = false;
    var message = '';
    switch (_search.state) {
      case CrossingSearchComputing():
        message = l10n.crossingsComputing;
      case CrossingSearchError():
        message = l10n.crossingsFailed;
      case CrossingSearchStopped():
        // The canceled toast says it (ZOD-NFR-001); the area shows the filters
        // only.
        stopped = true;
      case CrossingSearchDone(:final result):
        switch (result) {
          case CrossingQuerySuccess(rows: final found, :final total):
            counter = l10n.crossingsCount(total);
            if (found.isEmpty) {
              message = l10n.crossingsNone;
            } else {
              canExport = true;
              rows = WheelCrossingResults(
                rows: found,
                onSelected: (crossing) =>
                    _goTo(crossing, animate: animate, topInset: topInset),
              );
            }
          case CrossingQueryRejected():
            message = _rejection(l10n);
          case CrossingQueryFailed(:final failure):
            message = switch (failure) {
              CrossingEphemerisFailure(failure: OutsideSupportedRange()) =>
                _outsideSupported(l10n),
              CrossingEphemerisFailure(failure: OutOfCoveredRange()) =>
                l10n.rangeDataUnavailable,
              CrossingUnshownReversal() ||
              CrossingUnexplainedJump() => l10n.crossingsFailed,
            };
        }
    }
    return ZodiannPanel(
      bodyPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      head: ZodiannPanelHead(
        title: l10n.crossingsTitle,
        meta: counter,
        end: _exportButton(l10n, enabled: canExport),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WheelCrossingFilters(),
          if (!stopped) rows ?? _Message(message),
        ],
      ),
    );
  }
}

/// One line in place of the rows, announced when it changes.
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(ZodiannSpace.s5),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.extension<ZodiannTextStyles>()!.small.copyWith(
            color: theme.extension<ZodiannSurfaces>()!.text2,
          ),
        ),
      ),
    );
  }
}
