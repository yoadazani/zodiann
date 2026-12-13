import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart'
    show OffsetDateTime, SquareConfig, SquareMode;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannBanner,
        ZodiannBannerVariant,
        ZodiannButton,
        ZodiannButtonVariant,
        ZodiannIcon,
        ZodiannIcons,
        ZodiannLocalizations,
        ZodiannSpace;

import '../state/square_derived.dart';
import '../state/square_show_today.dart';
import '../state/square_state.dart';

/// The Square screen's "Show up to today" / "Show up to now" button and the
/// message it can leave (SQ-6, ZOD-SQR-004). Numbers mode has no today, so
/// nothing is shown there.
///
/// A press asks `SquareController.showUpToToday` to size the square to hold
/// today's cell, choose Custom and select the cell. Then it calls [onReveal]
/// with the cell number, after the state has changed: the screen that owns the
/// square's scroll container (ZOD-SQR-015, ZOD-SQR-020) scrolls the cell into
/// view. This widget never scrolls.
///
/// When the anchor is after today, or today is beyond the largest square, a
/// banner says so (under the button, unless [arrange] places it elsewhere).
/// The banner belongs to the state it
/// describes: it is shown only while the mode, anchor and size are as they
/// were right after that press; changing any of them removes it, and it does
/// not return if they change back. It does not
/// watch the clock; the next press recomputes it.
class SquareShowTodayButton extends ConsumerStatefulWidget {
  /// The button and its message.
  const SquareShowTodayButton({super.key, this.onReveal, this.arrange});

  /// Places the button and its message in the parent's layout (both null in
  /// numbers mode; the message is null while there is none). The default is
  /// a column of the two.
  final Widget Function(Widget? button, Widget? banner)? arrange;

  /// Called with today's cell number after a press that resized the square
  /// and selected that cell. Not called when a message is shown instead.
  final ValueChanged<int>? onReveal;

  @override
  ConsumerState<SquareShowTodayButton> createState() =>
      _SquareShowTodayButtonState();
}

/// A message and the state it describes.
typedef _Notice = ({
  SquareShowTodayPlan plan,
  SquareMode mode,
  OffsetDateTime anchor,
  int size,
});

class _SquareShowTodayButtonState extends ConsumerState<SquareShowTodayButton> {
  _Notice? _notice;

  void _press() {
    final controller = ref.read(squareStateProvider.notifier);
    final plan = controller.showUpToToday().plan;
    final s = ref.read(squareStateProvider);
    switch (plan) {
      case SquareShowTodayFits(:final cell):
        setState(() => _notice = null);
        widget.onReveal?.call(cell);
      case SquareShowTodayAnchorAfter() || SquareShowTodayTooFar():
        setState(
          () => _notice = (
            plan: plan,
            mode: s.mode,
            anchor: s.anchor,
            size: s.size,
          ),
        );
      case SquareShowTodayNotApplicable():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(squareStateProvider);
    // The message describes one state. The first time the mode, anchor or size
    // differs from it, the message is gone for good: a return to those values
    // must not bring back (or re-announce) a message about an earlier press.
    ref.listen(squareStateProvider, (_, next) {
      final notice = _notice;
      if (notice != null &&
          (notice.mode != next.mode ||
              notice.anchor != next.anchor ||
              notice.size != next.size)) {
        setState(() => _notice = null);
      }
    });
    if (s.mode == SquareMode.numbers) {
      return widget.arrange?.call(null, null) ?? const SizedBox.shrink();
    }
    final l10n = ZodiannLocalizations.of(context);
    final dateTime = s.mode == SquareMode.datetime;

    final notice = _notice;
    final current =
        notice != null &&
        notice.mode == s.mode &&
        notice.anchor == s.anchor &&
        notice.size == s.size;
    Widget? banner;
    if (current) {
      switch (notice.plan) {
        case SquareShowTodayAnchorAfter():
          banner = ZodiannBanner(
            variant: ZodiannBannerVariant.neutral,
            icon: ZodiannIcons.info,
            message: dateTime
                ? l10n.squareShowNowAnchorAfter
                : l10n.squareShowTodayAnchorAfter,
          );
        case SquareShowTodayTooFar():
          banner = ZodiannBanner(
            variant: ZodiannBannerVariant.neutral,
            icon: ZodiannIcons.alert,
            message: dateTime
                ? l10n.squareShowNowTooFar(maxCustomCells, SquareConfig.maxSize)
                : l10n.squareShowTodayTooFar(
                    maxCustomCells,
                    SquareConfig.maxSize,
                  ),
          );
        case SquareShowTodayFits() || SquareShowTodayNotApplicable():
          break;
      }
    }

    final button = ZodiannButton(
      label: dateTime ? l10n.squareShowNow : l10n.squareShowToday,
      variant: ZodiannButtonVariant.accentOutline,
      icon: const ZodiannIcon(ZodiannIcons.target),
      onPressed: _press,
    );
    final arrange = widget.arrange;
    if (arrange != null) return arrange(button, banner);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: button),
        if (banner != null) ...[
          const SizedBox(height: ZodiannSpace.s3),
          banner,
        ],
      ],
    );
  }
}
