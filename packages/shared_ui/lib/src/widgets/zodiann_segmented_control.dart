import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../icons/zodiann_icon.dart';
import '../icons/zodiann_icon_data.dart';
import '../theme/tokens/zodiann_dimensions.dart';
import '../theme/tokens/zodiann_states.dart';
import '../theme/zodiann_layout.dart';
import '../theme/zodiann_surfaces.dart';
import '../theme/zodiann_text_styles.dart';
import 'zodiann_pressable.dart';

/// One option of a [ZodiannSegmentedControl].
final class ZodiannSegment<T> {
  /// An option with its [value] and localized [label].
  const ZodiannSegment({
    required this.value,
    required this.label,
    this.icon,
    this.planned = false,
  });

  /// What [ZodiannSegmentedControl.onChanged] reports.
  final T value;

  /// The localized text, including any "(planned)" wording.
  final String label;

  /// An optional 16 px icon before the label.
  final ZodiannIconData? icon;

  /// A planned-but-unavailable option: 40 % opacity, not focusable, not
  /// selectable by tap, mouse, keyboard or screen reader (MASTER §10, D19).
  final bool planned;
}

/// How a [ZodiannSegmentedControl] lays its segments out at the current
/// width and text scale (ZOD-UI-016).
@visibleForTesting
enum ZodiannSegmentedMode {
  /// One line, equal-width segments: every label fits.
  oneLine,

  /// Side by side, labels wrapped at word boundaries onto up to two lines.
  wrapped,

  /// One segment per row, full width.
  stacked,
}

// Slack for floating-point text widths.
const double _epsilon = 0.01;

// A tall-and-short sample that sets the line height the thumb is sized from.
const String _lineProbe = 'Ag';

/// What laying a label out under one set of constraints measured.
@visibleForTesting
final class LabelMetrics {
  const LabelMetrics({
    required this.width,
    required this.height,
    required this.minIntrinsicWidth,
    required this.exceedsMaxLines,
  });

  /// The laid-out paragraph's width and height.
  final double width;
  final double height;

  /// The width of the label's longest unbreakable chunk.
  final double minIntrinsicWidth;

  /// Whether the label needs more lines than the limit allowed.
  final bool exceedsMaxLines;
}

/// Measures segment labels the way the rendered `Text` lays them out, and
/// keeps the answers, so a rebuild with the same inputs lays nothing out.
///
/// An answer depends on the label, the room, the line limit and four inputs
/// shared by all labels: the style, the direction, the text scale and the
/// locale. [use] names those four; a change of any of them (or of the system
/// fonts, see [invalidate]) drops every answer.
@visibleForTesting
final class SegmentLabelMeasurer {
  /// The most answers kept; the cache is emptied when it is full. A width that
  /// animates asks a new room question each frame, so it must stay bounded.
  static const int maxEntries = 256;

  TextStyle? _style;
  TextDirection? _direction;
  TextScaler? _scaler;
  Locale? _locale;
  final Map<(String, double?, int?), LabelMetrics> _answers = {};

  /// How many text layouts this measurer has done.
  int layouts = 0;

  /// How many answers are kept.
  int get entries => _answers.length;

  /// Sets the inputs shared by all labels; drops the answers if they changed.
  void use({
    required TextStyle style,
    required TextDirection direction,
    required TextScaler scaler,
    required Locale? locale,
  }) {
    if (style != _style ||
        direction != _direction ||
        scaler != _scaler ||
        locale != _locale) {
      invalidate();
    }
    _style = style;
    _direction = direction;
    _scaler = scaler;
    _locale = locale;
  }

  /// Drops every answer (the inputs did not change but the glyphs may have).
  void invalidate() => _answers.clear();

  /// [text] laid out in [room] (unbounded when null) on at most [maxLines]
  /// lines (any number when null).
  LabelMetrics of(String text, {double? room, int? maxLines}) {
    final key = (text, room, maxLines);
    final known = _answers[key];
    if (known != null) return known;
    final painter = TextPainter(
      text: TextSpan(text: text, style: _style),
      textDirection: _direction,
      textScaler: _scaler!,
      locale: _locale,
      maxLines: maxLines,
    );
    if (room == null) {
      painter.layout();
    } else {
      painter.layout(maxWidth: room);
    }
    layouts++;
    final answer = LabelMetrics(
      width: painter.width,
      height: painter.height,
      // In a room narrower than a word the engine may report the width of the
      // pieces it had to break the word into (on a Galaxy A51: 22.9 dp for a
      // word 88.2 dp wide), so the longest word comes from a layout without a
      // width limit, which has no forced break.
      minIntrinsicWidth: room == null
          ? painter.minIntrinsicWidth
          : of(text).minIntrinsicWidth,
      exceedsMaxLines: painter.didExceedMaxLines,
    );
    painter.dispose();
    if (_answers.length >= maxEntries) _answers.clear();
    return _answers[key] = answer;
  }
}

/// The segmented control (MASTER.md §10; kit.css `.seg`): a `bg-raised`
/// track with a 3 px inset and a `surface-3` thumb, with an inset 1 px
/// `accent-line` ring, on the selected segment.
///
/// - **Size:** the drawn track is 40 high (3 inset + 32 thumb + 3, inside a
///   1 px border) in a 44 high layout box, so each segment's hit slot is 44
///   high (MASTER §14), like a 40 px button. Thumbs grow beyond 32 with the
///   text scale.
/// - **Stretch:** on a phone ([expand] null) the control fills its row with
///   equal segments (MASTER §6); above phone width it is content-wide. With an
///   unbounded width it falls back to content width.
/// - **Adaptive layout (ZOD-UI-016):** while every label fits its segment on
///   one line the control is [ZodiannSegmentedMode.oneLine]. Otherwise, when no
///   word is wider than its segment and no label needs more than two lines, the
///   labels wrap at word boundaries ([ZodiannSegmentedMode.wrapped]); otherwise
///   the segments stack, one full-width row each, at least 44 high and 8 apart
///   ([ZodiannSegmentedMode.stacked]). The whole control switches together and
///   re-chooses when the width or the text scale changes. Only a single
///   unbreakable chunk wider than the whole row is ellipsized, at two lines.
/// - **Selection:** tap, mouse, Enter or Space on an enabled, unselected
///   segment calls [onChanged]. Each enabled segment is a tab stop; Left and
///   Right (what is on screen, so mirrored in RTL) move focus to the
///   neighbouring enabled segment without selecting, and stop at the ends. In
///   the stacked mode Up and Down do this instead, and Left and Right go to the
///   next enclosing handler.
/// - **Selected look:** the label is `text`; the icon is `accent-strong`
///   (kit.css and the component sheet; MASTER §10 says `text`).
/// - **Motion:** fill, ring and ink crossfade linearly over 120 ms, instantly
///   under reduced motion.
///
/// The keyboard focus ring is painted by the control itself, above every
/// segment (a selected neighbour never covers it), 4 px beyond the focused
/// thumb; the control never clips. Not for intrinsic measurement (it reads
/// its constraints). A segment shorter than 44 px keeps its natural width in a
/// 44 px slot, so the visible gap beside it is wider than 2 px.
class ZodiannSegmentedControl<T> extends StatefulWidget {
  /// A control over [segments] showing [value] as selected.
  ZodiannSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.expand,
    this.semanticLabel,
    this.tightSegments = false,
  }) : assert(segments.isNotEmpty, 'a segmented control needs a segment'),
       assert(
         segments.map((s) => s.value).toSet().length == segments.length,
         'segment values must be unique',
       ),
       assert(
         segments.any((s) => s.value == value && !s.planned),
         'value must name an existing, non-planned segment',
       );

  /// The options, in logical order.
  final List<ZodiannSegment<T>> segments;

  /// The selected segment's value.
  final T value;

  /// Called with the value of a newly chosen segment. Null disables the whole
  /// control.
  final ValueChanged<T>? onChanged;

  /// Whether to fill the available width with equal segments. Null is
  /// automatic: true on a phone, false above.
  final bool? expand;

  /// Names the group for screen readers.
  final String? semanticLabel;

  /// Narrows each segment's side padding from 12 to 4, so that more segments
  /// fit a phone row with their labels whole.
  final bool tightSegments;

  @override
  State<ZodiannSegmentedControl<T>> createState() =>
      _ZodiannSegmentedControlState<T>();
}

class _ZodiannSegmentedControlState<T>
    extends State<ZodiannSegmentedControl<T>> {
  // One node per enabled segment, keyed by value; stale ones are disposed
  // after the frame, never while the old detector still holds them.
  final Map<T, FocusNode> _nodes = {};

  // The focus ring is drawn above the row, so it needs each thumb's box.
  // Keyed on the thumb, not the 44 px slot around it, so the ring hugs it.
  final Map<T, GlobalKey> _thumbKeys = {};

  // Each segment's slot keeps its element when the layout swaps between a row
  // and a column, so focus and animations survive a mode change.
  final Map<T, GlobalKey> _slotKeys = {};

  // Whether the last layout stacked the segments. Written during layout and
  // read only when a key is handled, so it needs no setState.
  bool _vertical = false;

  /// The label measurements, kept across builds.
  @visibleForTesting
  final SegmentLabelMeasurer measurer = SegmentLabelMeasurer();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_rebuild);
    FocusManager.instance.addHighlightModeListener(_rebuildOnMode);
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  // New system fonts change the glyphs, not the inputs the measurer sees.
  void _fontsChanged() {
    measurer.invalidate();
    if (mounted) setState(() {});
  }

  T? _ringValue;

  T? _focusedValue() {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return null;
    }
    for (final item in widget.segments) {
      if (_nodes[item.value]?.hasPrimaryFocus ?? false) return item.value;
    }
    return null;
  }

  void _rebuild() {
    // Any focus change in the app lands here; only a change of the ring's
    // target needs a rebuild.
    if (mounted && _focusedValue() != _ringValue) setState(() {});
  }

  void _rebuildOnMode(FocusHighlightMode _) => _rebuild();

  bool get _interactive => widget.onChanged != null;

  FocusNode? _nodeFor(ZodiannSegment<T> segment) {
    if (!_interactive || segment.planned) return null;
    return _nodes.putIfAbsent(
      segment.value,
      () => FocusNode(debugLabel: 'segment ${segment.label}'),
    );
  }

  void _pruneAfterFrame() {
    final live = {
      for (final s in widget.segments)
        if (_interactive && !s.planned) s.value,
    };
    _thumbKeys.removeWhere(
      (key, _) => !widget.segments.any((s) => s.value == key),
    );
    _slotKeys.removeWhere(
      (key, _) => !widget.segments.any((s) => s.value == key),
    );
    final stale = [
      for (final key in _nodes.keys)
        if (!live.contains(key)) key,
    ];
    if (stale.isEmpty) return;
    final nodes = [for (final key in stale) _nodes.remove(key)!];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final node in nodes) {
        node.dispose();
      }
    });
  }

  @override
  void didUpdateWidget(ZodiannSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pruneAfterFrame();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_rebuild);
    FocusManager.instance.removeHighlightModeListener(_rebuildOnMode);
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  List<FocusNode> _enabledNodesInOrder() => [
    for (final s in widget.segments)
      if (_nodes[s.value] != null) _nodes[s.value]!,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final direction = Directionality.of(context);
    final labelStyle = theme.extension<ZodiannTextStyles>()!.small.copyWith(
      fontWeight: FontWeight.w500,
    );
    measurer.use(
      style: labelStyle,
      direction: direction,
      scaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    final look = _Look(
      surfaces: theme.extension<ZodiannSurfaces>()!,
      labelStyle: labelStyle,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : ZodiannStates.selectionDuration,
    );
    final metrics = _Metrics<T>(
      measurer: measurer,
      segments: widget.segments,
      inset: widget.tightSegments
          ? ZodiannSize.segmentTightPadding
          : ZodiannSpace.s3,
      expand: widget.expand ?? ZodiannLayout.of(context) == ZodiannLayout.phone,
    );

    // The focused segment (keyboard highlight only), if any.
    _ringValue = _focusedValue();
    final ringTarget = _ringValue == null ? null : _thumbKeys[_ringValue];

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      child: Actions(
        actions: {
          DirectionalFocusIntent: _SideAction(
            nodes: _enabledNodesInOrder,
            rtl: direction == TextDirection.rtl,
            outer: context,
            vertical: () => _vertical,
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _layout(look, metrics, constraints, ringTarget),
        ),
      ),
    );
  }

  // Chooses the mode for [constraints] and lays the segments out in it.
  Widget _layout(
    _Look look,
    _Metrics<T> metrics,
    BoxConstraints constraints,
    GlobalKey? ringTarget,
  ) {
    final bounded = constraints.hasBoundedWidth;
    final mode = bounded
        ? metrics.chooseMode(constraints.maxWidth)
        : ZodiannSegmentedMode.oneLine;
    _vertical = mode == ZodiannSegmentedMode.stacked;
    // The mode marker is for tests; the ring is drawn above the segments.
    final overlay = [
      SizedBox.shrink(key: ValueKey(mode)),
      Positioned.fill(
        child: IgnorePointer(
          child: _RingLayer(target: ringTarget, color: look.surfaces.focus),
        ),
      ),
    ];
    return _vertical
        ? _stack(look, metrics, constraints.maxWidth, overlay)
        : _row(look, metrics, constraints, mode, overlay);
  }

  // One full-width segment per row, in a track that hugs them.
  Widget _stack(
    _Look look,
    _Metrics<T> metrics,
    double maxWidth,
    List<Widget> overlay,
  ) {
    final wide = math.max(0.0, maxWidth - 2 * _frame);
    return Stack(
      children: [
        _track(
          look,
          Padding(
            padding: const EdgeInsets.all(_frame),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ZodiannSpace.s2,
              children: [
                for (final item in widget.segments)
                  KeyedSubtree(
                    key: ValueKey(item.value),
                    child: _stackedSegment(look, metrics, item, wide),
                  ),
              ],
            ),
          ),
        ),
        ...overlay,
      ],
    );
  }

  // The segments side by side (one line or wrapped), in a track that is 44 high
  // in layout and at least 40 drawn, taller for large text.
  Widget _row(
    _Look look,
    _Metrics<T> metrics,
    BoxConstraints constraints,
    ZodiannSegmentedMode mode,
    List<Widget> overlay,
  ) {
    final bounded = constraints.hasBoundedWidth;
    final widths = bounded
        ? metrics.rowWidths(math.max(0.0, constraints.maxWidth - 2 * _frame))
        : const <double>[];
    final thumbHeight = metrics.rowThumbHeight(mode, widths);
    final trackHeight = thumbHeight + 2 * _frame;
    final layoutHeight = math.max(ZodiannSize.minTouchTarget, trackHeight);
    final trackInset = (layoutHeight - trackHeight) / 2;
    return SizedBox(
      height: layoutHeight,
      child: Stack(
        // The row is as tall as one slot, the track may be taller (large
        // text): keep the row centred so the thumb stays 4 px inside.
        alignment: AlignmentDirectional.centerStart,
        children: [
          Positioned.fill(
            top: trackInset,
            bottom: trackInset,
            child: _track(look, const SizedBox.expand()),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _frame),
            child: Row(
              mainAxisSize: metrics.expand && bounded
                  ? MainAxisSize.max
                  : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: ZodiannSize.segmentGap,
              children: [
                for (final item in widget.segments)
                  _rowSlot(look, metrics, item, bounded, thumbHeight, mode),
              ],
            ),
          ),
          ...overlay,
        ],
      ),
    );
  }

  // How a segment shares its row: natural width without a bound, an equal
  // share when expanding, otherwise its natural width, shrinking in proportion
  // when the parent is narrower.
  Widget _rowSlot(
    _Look look,
    _Metrics<T> metrics,
    ZodiannSegment<T> item,
    bool bounded,
    double thumbHeight,
    ZodiannSegmentedMode mode,
  ) {
    final key = ValueKey(item.value);
    if (!bounded) {
      return KeyedSubtree(
        key: key,
        child: _segment(look, metrics, item, false, thumbHeight, mode),
      );
    }
    if (metrics.expand) {
      return Expanded(
        key: key,
        child: _segment(look, metrics, item, true, thumbHeight, mode),
      );
    }
    return Flexible(
      key: key,
      flex: metrics.natural(item).ceil(),
      child: _segment(look, metrics, item, false, thumbHeight, mode),
    );
  }

  // A full-width segment whose thumb is its 44 dp (or taller) hit area.
  Widget _stackedSegment(
    _Look look,
    _Metrics<T> metrics,
    ZodiannSegment<T> item,
    double wide,
  ) {
    final room = metrics.contentRoom(item, wide);
    return _segment(
      look,
      metrics,
      item,
      true,
      metrics.stackedThumbHeight(item, room),
      ZodiannSegmentedMode.stacked,
      room: room,
    );
  }

  Widget _track(_Look look, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: look.surfaces.bgRaised,
      borderRadius: ZodiannRadius.control,
      border: Border.all(color: look.surfaces.lineSoft, width: _ring),
    ),
    child: child,
  );

  // One segment: its press slot around the animated thumb and label.
  Widget _segment(
    _Look look,
    _Metrics<T> metrics,
    ZodiannSegment<T> segment,
    bool stretch,
    double thumbHeight,
    ZodiannSegmentedMode mode, {
    double room = 0,
  }) {
    final s = look.surfaces;
    final selected = segment.value == widget.value;
    final ink = selected ? s.text : s.text2;
    final iconInk = selected ? s.accentStrong : s.text2;
    final onChanged = widget.onChanged;
    final enabled = onChanged != null && !segment.planned;
    final oneLine = mode == ZodiannSegmentedMode.oneLine;
    final stacked = mode == ZodiannSegmentedMode.stacked;
    // One unbreakable chunk wider than the whole stacked row cannot be shown;
    // only that label is cut, at two lines.
    final cut = stacked && !metrics.wordsFitStacked(segment, room);
    final thumb = AnimatedContainer(
      duration: look.duration,
      curve: Curves.linear,
      // The 1 px ring is part of the box, so the padding is the inset (the
      // sheet's 12) less that pixel and the content box never moves.
      padding: EdgeInsets.symmetric(
        horizontal: metrics.inset - ZodiannSize.hairline,
      ),
      decoration: BoxDecoration(
        color: selected ? s.surface3 : s.surface3.withAlpha(0),
        borderRadius: ZodiannRadius.segmentThumb,
        border: Border.all(
          color: selected ? s.accentLine : s.accentLine.withAlpha(0),
          width: _ring,
        ),
      ),
      child: Center(
        widthFactor: stretch ? null : 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: ZodiannSize.segmentIconGap,
          children: [
            if (segment.icon != null)
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: iconInk),
                duration: look.duration,
                curve: Curves.linear,
                builder: (context, color, _) => ZodiannIcon(
                  segment.icon!,
                  size: ZodiannSize.iconSmall,
                  color: color,
                ),
              ),
            Flexible(
              child: AnimatedDefaultTextStyle(
                style: look.labelStyle.copyWith(color: ink),
                duration: look.duration,
                curve: Curves.linear,
                textAlign: oneLine ? null : TextAlign.center,
                maxLines: oneLine
                    ? 1
                    : stacked && !cut
                    ? null
                    : 2,
                softWrap: !oneLine,
                overflow: oneLine || !stacked || cut
                    ? TextOverflow.ellipsis
                    : TextOverflow.clip,
                child: Text(segment.label),
              ),
            ),
          ],
        ),
      ),
    );
    return ZodiannPressable(
      key: _slotKeys.putIfAbsent(segment.value, GlobalKey.new),
      focusRing: false,
      onPressed: !enabled
          ? null
          : selected
          ? () {}
          : () => onChanged(segment.value),
      semanticLabel: segment.label,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      disabledOpacity: segment.planned ? ZodiannStates.plannedOpacity : null,
      focusNode: _nodeFor(segment),
      child: KeyedSubtree(
        key: _thumbKeys.putIfAbsent(segment.value, GlobalKey.new),
        // The height is fixed outside the animated box: it follows the layout
        // (mode, text scale) at once and never restarts the colour animation
        // when a parent lays the control out more than once.
        child: SizedBox(height: thumbHeight, child: thumb),
      ),
    );
  }
}

// The 1 px hairline of the track and of the selected thumb's ring.
const double _ring = ZodiannSize.hairline;

// The track's inset (3) plus its border, between the track's edge and a thumb.
const double _frame = ZodiannSize.segmentTrackInset + _ring;

/// What the segments are drawn with, taken from the theme once per build.
class _Look {
  const _Look({
    required this.surfaces,
    required this.labelStyle,
    required this.duration,
  });

  final ZodiannSurfaces surfaces;
  final TextStyle labelStyle;
  final Duration duration;
}

/// The arithmetic of the layout: how wide each segment is, which mode fits and
/// how tall the thumbs are. Label measurements come from the [measurer], so
/// asking twice costs nothing.
class _Metrics<T> {
  _Metrics({
    required this.measurer,
    required this.segments,
    required this.inset,
    required this.expand,
  });

  final SegmentLabelMeasurer measurer;
  final List<ZodiannSegment<T>> segments;

  /// A segment's side padding: 12, or 4 when tight.
  final double inset;

  /// Whether the segments share the width equally.
  final bool expand;

  double _iconPart(ZodiannSegment<T> segment) => segment.icon == null
      ? 0
      : ZodiannSize.iconSmall + ZodiannSize.segmentIconGap;

  /// A segment's width when its label is on one line.
  double natural(ZodiannSegment<T> segment) =>
      2 * inset +
      _iconPart(segment) +
      measurer.of(segment.label, maxLines: 1).width;

  /// The room a label has inside a segment [segmentWidth] wide (the thumb's
  /// padding plus its 1 px ring is [inset] a side).
  double contentRoom(ZodiannSegment<T> segment, double segmentWidth) =>
      math.max(0, segmentWidth - 2 * inset - _iconPart(segment));

  /// The width of each segment in a row of [available] width.
  List<double> rowWidths(double available) {
    final free = math.max(
      0.0,
      available - (segments.length - 1) * ZodiannSize.segmentGap,
    );
    if (expand) return [for (final _ in segments) free / segments.length];
    final naturals = [for (final item in segments) natural(item)];
    final sum = naturals.fold<double>(0, (a, b) => a + b);
    if (sum <= free) return naturals;
    return [for (final n in naturals) free * n / sum];
  }

  // The label's block height when laid out in [room].
  double _blockHeight(ZodiannSegment<T> segment, double room, int? maxLines) =>
      measurer.of(segment.label, room: room, maxLines: maxLines).height;

  // Whether every word of [segment] fits [room] and the label needs no more
  // than two lines.
  bool _wrapsWhole(ZodiannSegment<T> segment, double room) {
    final m = measurer.of(segment.label, room: room, maxLines: 2);
    return m.minIntrinsicWidth <= room + _epsilon && !m.exceedsMaxLines;
  }

  /// Whether every word of [segment] fits [room] (laid out on any number of
  /// lines): false only for one unbreakable chunk wider than the whole row.
  bool wordsFitStacked(ZodiannSegment<T> segment, double room) =>
      measurer.of(segment.label, room: room).minIntrinsicWidth <=
      room + _epsilon;

  /// The mode for a control [maxWidth] wide: one line when every label fits its
  /// segment, wrapped when every segment is at least 44 wide and every label
  /// wraps whole in two lines, otherwise stacked.
  ZodiannSegmentedMode chooseMode(double maxWidth) {
    final widths = rowWidths(math.max(0.0, maxWidth - 2 * _frame));
    var oneLine = true;
    for (var i = 0; i < segments.length; i++) {
      if (natural(segments[i]) > widths[i] + _epsilon) oneLine = false;
    }
    if (oneLine) return ZodiannSegmentedMode.oneLine;
    for (var i = 0; i < segments.length; i++) {
      if (widths[i] < ZodiannSize.minTouchTarget ||
          !_wrapsWhole(segments[i], contentRoom(segments[i], widths[i]))) {
        return ZodiannSegmentedMode.stacked;
      }
    }
    return ZodiannSegmentedMode.wrapped;
  }

  /// The one thumb height of a row: 32, taller once the text scale needs it,
  /// and in the wrapped mode tall enough for the tallest two-line block.
  double rowThumbHeight(ZodiannSegmentedMode mode, List<double> widths) {
    final lineHeight = measurer.of(_lineProbe).height;
    var height = math.max(
      ZodiannSize.segmentThumb,
      lineHeight + 2 * ZodiannSize.hairline,
    );
    if (mode == ZodiannSegmentedMode.wrapped) {
      for (var i = 0; i < segments.length; i++) {
        final room = contentRoom(segments[i], widths[i]);
        height = math.max(
          height,
          _blockHeight(segments[i], room, 2) + 2 * ZodiannSpace.s1,
        );
      }
    }
    return height;
  }

  /// A stacked thumb's height: its 44 dp hit area, taller for a label of
  /// several lines in [room].
  double stackedThumbHeight(ZodiannSegment<T> segment, double room) {
    final fits = wordsFitStacked(segment, room);
    return math.max(
      ZodiannSize.minTouchTarget,
      _blockHeight(segment, room, fits ? null : 2) + 2 * ZodiannSpace.s1,
    );
  }
}

/// In a row, Left and Right move focus to the neighbouring enabled segment and
/// stop at the ends; Up and Down are handed to the next enclosing handler (the
/// default focus traversal, or an outer `Actions`). Stacked, the roles swap:
/// Up and Down move, and at the first or last segment they too are handed on,
/// so focus can leave the control. In Flutter 3.50 the nearest action of a
/// type answers a key even when it reports itself disabled, so this action
/// cannot simply decline a key.
class _SideAction extends Action<DirectionalFocusIntent> {
  _SideAction({
    required this.nodes,
    required this.rtl,
    required this.outer,
    required this.vertical,
  });

  final List<FocusNode> Function() nodes;
  final bool rtl;

  /// Whether the segments are stacked: then Up and Down move focus and Left
  /// and Right go to the outer handler, and the reverse otherwise.
  final bool Function() vertical;

  /// A context above this control's `Actions`, to find the outer handler.
  final BuildContext outer;

  bool _onMyAxis(TraversalDirection d) => vertical()
      ? d == TraversalDirection.up || d == TraversalDirection.down
      : d == TraversalDirection.left || d == TraversalDirection.right;

  // The enabled segment [d] leads to from the focused one, if any. Stacked, up
  // is the previous segment; in a row, on screen, left is the previous segment
  // in LTR and the next in RTL.
  FocusNode? _neighbour(TraversalDirection d) {
    final list = nodes();
    final at = list.indexWhere((n) => n.hasPrimaryFocus);
    if (at < 0) return null;
    final towardStart = vertical()
        ? d == TraversalDirection.up
        : (d == TraversalDirection.left) != rtl;
    final to = at + (towardStart ? -1 : 1);
    return to >= 0 && to < list.length ? list[to] : null;
  }

  // A row keeps the key at its ends; a stack hands it on there, to let focus
  // leave.
  bool _owns(TraversalDirection d) =>
      _onMyAxis(d) && (!vertical() || _neighbour(d) != null);

  // The other axis counts as handled only when the outer handler would handle
  // them, so a missing or disabled one does not swallow the key.
  @override
  bool consumesKey(DirectionalFocusIntent intent) {
    if (_owns(intent.direction)) return true;
    final next = Actions.maybeFind<DirectionalFocusIntent>(
      outer,
      intent: intent,
    );
    return next != null && next.isEnabled(intent) && next.consumesKey(intent);
  }

  @override
  Object? invoke(DirectionalFocusIntent intent) {
    final direction = intent.direction;
    if (!_owns(direction)) {
      final next = Actions.maybeFind<DirectionalFocusIntent>(
        outer,
        intent: intent,
      );
      if (next == null) return null;
      return Actions.of(outer).invokeActionIfEnabled(next, intent).$2;
    }
    final to = _neighbour(direction);
    // As the default traversal does: focus it and scroll it into view. At the
    // end of a row there is nothing to move to and the key stops here.
    if (to != null) {
      FocusTraversalPolicy.defaultTraversalRequestFocusCallback(to);
    }
    return null;
  }
}

/// Paints the keyboard focus ring of the focused segment above the whole row.
///
/// Drawn here rather than by each segment because the selected neighbour's
/// opaque thumb starts exactly where the ring does (the segment gap is 2 px)
/// and would paint over it.
class _RingLayer extends LeafRenderObjectWidget {
  const _RingLayer({required this.target, required this.color});

  /// The focused segment's slot, or null for no ring.
  final GlobalKey? target;
  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRingLayer(target: target, color: color);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderRingLayer renderObject,
  ) {
    renderObject
      ..target = target
      ..color = color;
  }
}

class _RenderRingLayer extends RenderBox {
  _RenderRingLayer({required this._target, required this._color});

  GlobalKey? _target;
  set target(GlobalKey? v) {
    if (v == _target) return;
    _target = v;
    markNeedsPaint();
  }

  Color _color;
  set color(Color v) {
    if (v == _color) return;
    _color = v;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    // Valid because nothing between the thumb and this layer is a repaint
    // boundary: a thumb that moves repaints this layer with it. Add an
    // explicit invalidation if one is ever introduced.
    final slot = _target?.currentContext?.findRenderObject();
    if (slot is! RenderBox || !slot.attached || !slot.hasSize) return;
    final thumb = MatrixUtils.transformRect(
      slot.getTransformTo(this),
      Offset.zero & slot.size,
    );
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx + thumb.left, offset.dy + thumb.top);
    ZodiannFocusRingPainter(
      show: true,
      color: _color,
    ).paint(canvas, thumb.size);
    canvas.restore();
  }
}
