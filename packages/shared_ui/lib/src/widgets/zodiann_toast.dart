import 'package:material_ui/material_ui.dart';

import '../theme/tokens/zodiann_dimensions.dart';
import '../theme/zodiann_elevation.dart';
import '../theme/zodiann_surfaces.dart';
import '../theme/zodiann_text_styles.dart';
import 'zodiann_pressable.dart';

/// Which of the design's Feedback toasts (MASTER.md §10): the status dot's
/// colour and what the toast may do.
enum ZodiannToastKind {
  /// Export preparing, or a long computation: an `accent` dot and a progress
  /// bar. It cannot be dismissed by the user; its owner ends it.
  progress,

  /// Saved (export): an `ok` dot, normally with a Share action.
  saved,

  /// Canceled: a `text-3` dot, text only.
  canceled,

  /// Failed: a `danger` dot; the caller writes the cause and the remedy into
  /// the message.
  error,
}

/// One toast (ZOD-UI-011; kit.css `.toast`): a status dot, a message that
/// wraps, an optional progress bar under it and an optional action at the end.
///
/// It draws one toast at its parent's width. [ZodiannToastHost] sizes, stacks
/// and positions toasts and owns their lifetime; every string comes from the
/// caller (L-8), as with `ZodiannBanner`.
///
/// A [ZodiannToastKind.progress] toast shows [progress] (0 to 1), or an
/// indeterminate bar when [progress] is null (an export reports no fraction),
/// and cannot be dismissed. Any other kind may pass [onDismiss] (with its [dismissLabel]):
/// the dot and message are then the dismiss control (tap, Enter, Space or a
/// screen-reader activation); the action beside it is separate and never
/// dismisses.
///
/// The toast is a live region only for the terminal kinds. A progress toast is
/// not, so a changing percent is not read on every update.
class ZodiannToast extends StatelessWidget {
  /// A toast of [kind] showing [message].
  const ZodiannToast({
    super.key,
    required this.kind,
    required this.message,
    this.progress,
    this.actionLabel,
    this.onAction,
    this.actionSpent = false,
    this.dismissLabel,
    this.onDismiss,
  }) : assert(
         kind == ZodiannToastKind.progress
             ? progress == null || (progress >= 0 && progress <= 1)
             : progress == null,
         'only a progress toast has a fraction, in 0 to 1',
       ),
       assert(
         kind != ZodiannToastKind.progress || onDismiss == null,
         'a progress toast cannot be dismissed by the user',
       ),
       assert(
         (actionLabel == null) == (onAction == null),
         'an action needs both its label and its callback',
       ),
       assert(
         onDismiss == null || dismissLabel != null,
         'a dismissible toast needs its dismiss label',
       );

  /// Which toast.
  final ZodiannToastKind kind;

  /// The localized message.
  final String message;

  /// The progress, 0 to 1, for [ZodiannToastKind.progress] only; null there
  /// means indeterminate (a segment slides along the track, or stands still
  /// when the user asked for no animation).
  final double? progress;

  /// The trailing action's localized label (Stop, Share), or null for none.
  final String? actionLabel;

  /// Called when the action is activated; null exactly when [actionLabel] is.
  final VoidCallback? onAction;

  /// Whether the action was already used: it is drawn disabled (42 %) and
  /// cannot be activated again until the owner replaces it.
  final bool actionSpent;

  /// The dismiss control's spoken hint; required with [onDismiss].
  final String? dismissLabel;

  /// Called when the user dismisses the toast; null for a toast that cannot be.
  final VoidCallback? onDismiss;

  bool get _terminal => kind != ZodiannToastKind.progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final e = theme.extension<ZodiannElevation>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;

    final dotColor = switch (kind) {
      ZodiannToastKind.progress => s.accent,
      ZodiannToastKind.saved => s.ok,
      ZodiannToastKind.canceled => s.text3,
      ZodiannToastKind.error => s.danger,
    };

    // The pressables are at least 44 high, so the row has no vertical padding
    // of its own: the status area carries it inside its child, and the action
    // is centred beside it. That keeps kit.css's height (about 44 for one
    // line) instead of inflating the toast by the action's slot.
    final status = Padding(
      padding: const EdgeInsets.symmetric(vertical: ZodiannSpace.s3),
      child: ExcludeSemantics(
        child: Row(
          children: [
            SizedBox.square(
              dimension: ZodiannSize.toastDot,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: ZodiannSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(message, style: styles.small.copyWith(color: s.text)),
                  if (kind == ZodiannToastKind.progress) ...[
                    const SizedBox(height: ZodiannSpace.s2),
                    _ProgressBar(
                      fraction: progress,
                      track: s.surface3,
                      fill: s.accent,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final dismiss = onDismiss;
    final Widget statusArea = dismiss == null
        ? Semantics(label: message, excludeSemantics: true, child: status)
        : ZodiannPressable(
            onPressed: dismiss,
            semanticLabel: message,
            semanticHint: dismissLabel,
            child: status,
          );

    final label = actionLabel;
    final action = label == null
        ? null
        : ZodiannPressable(
            onPressed: actionSpent ? null : onAction,
            semanticLabel: label,
            slotAlignment: AlignmentDirectional.centerEnd,
            child: Text(
              label,
              style: styles.small.copyWith(
                color: s.accentStrong,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

    return Semantics(
      container: true,
      liveRegion: _terminal,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: s.surface3,
          borderRadius: ZodiannRadius.control,
          // MASTER §4: the floating shadow, then the 1 px `line` ring painted
          // outside the box (ZodiannElevation.floatingOutline).
          boxShadow: [
            ...e.floating,
            BoxShadow(
              color: e.floatingOutline.color,
              spreadRadius: e.floatingOutline.width,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZodiannSpace.s4),
          child: Row(
            children: [
              Expanded(child: statusArea),
              if (action != null) ...[
                const SizedBox(width: ZodiannSpace.s3),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The progress bar (kit.css `.progress`): a 3 px track with a start-aligned
/// fill. With a [fraction] the fill is that wide and does not move; with none
/// (indeterminate) a segment slides along the track, and stands still at the
/// start when animations are disabled.
class _ProgressBar extends StatefulWidget {
  const _ProgressBar({
    required this.fraction,
    required this.track,
    required this.fill,
  });

  final double? fraction;
  final Color track;
  final Color fill;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar>
    with SingleTickerProviderStateMixin {
  /// The sliding segment's width, as a fraction of the track.
  static const double _segment = 0.3;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_ProgressBar old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// Runs the ticker only for an indeterminate bar with animations allowed.
  void _sync() {
    final animate =
        widget.fraction == null && !MediaQuery.disableAnimationsOf(context);
    if (animate) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fraction = widget.fraction;
    return ClipRRect(
      key: fraction == null
          ? const ValueKey('zodiann-toast-indeterminate-bar')
          : null,
      borderRadius: BorderRadius.circular(ZodiannSize.toastProgressRadius),
      child: ColoredBox(
        color: widget.track,
        child: SizedBox(
          height: ZodiannSize.toastProgressHeight,
          width: double.infinity,
          child: fraction == null
              ? AnimatedBuilder(
                  animation: _controller,
                  // The segment's left edge runs from the track's start to its
                  // end, so it stays inside the track (the track clips it).
                  builder: (context, child) => Align(
                    alignment: AlignmentDirectional(
                      -1 + 2 * _controller.value,
                      0,
                    ),
                    child: child,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: _segment,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: widget.fill),
                    ),
                  ),
                )
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: fraction.isNaN ? 0 : fraction.clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: widget.fill),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
