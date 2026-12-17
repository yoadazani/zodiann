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
import 'crossing_filter.dart';
import 'crossing_row.dart';
import 'crossing_search.dart';
import 'crossing_search_provider.dart';
import 'wheel_crossing_filters.dart';
import 'wheel_crossing_results.dart';

/// The degree-crossings panel (ZOD-WHL-021, WH-16 to WH-18, WH-20): the title
/// and the total, the filters, and the rows that match them. Needs a bounded
/// width.
///
/// The rows are computed by [wheelCrossingSearchProvider], again only when the
/// filter changes, and are kept here: they are derived and never stored. A
/// rejection or a failure is said in words, never shown as an empty table. The
/// Export button is ZOD-XLS-013's.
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

  @override
  void initState() {
    super.initState();
    _search = CrossingSearch(ref.read(wheelCrossingSearchProvider))
      ..addListener(() => setState(() {}));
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
  void dispose() {
    _search.dispose();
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
    var message = '';
    switch (_search.state) {
      case CrossingSearchComputing():
        message = l10n.crossingsComputing;
      case CrossingSearchError():
        message = l10n.crossingsFailed;
      case CrossingSearchStopped():
        break;
      case CrossingSearchDone(:final result):
        switch (result) {
          case CrossingQuerySuccess(rows: final found, :final total):
            counter = l10n.crossingsCount(total);
            if (found.isEmpty) {
              message = l10n.crossingsNone;
            } else {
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
      head: ZodiannPanelHead(title: l10n.crossingsTitle, meta: counter),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const WheelCrossingFilters(), rows ?? _Message(message)],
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
