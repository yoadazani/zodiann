import 'package:astro_core/astro_core.dart' show ZodiacPosition;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart'
    show ZodiannEntityNames, ZodiannLocalizations;

import 'canvas/wheel_focus_ring.dart';
import 'geometry/wheel_drag.dart';
import 'geometry/wheel_geometry.dart';
import 'geometry/wheel_proportions.dart';
import 'state/wheel_state.dart';
import 'time/leave_text_field.dart';

/// Turns the wheel by dragging it (ZOD-WHL-010, WH-8): in rotate-wheel mode
/// the longitude under the finger stays under it (D2). In change-date mode
/// (ZOD-WHL-011, WH-9) the wheel keeps its orientation and the moment moves
/// one day per degree swept counter-clockwise ([WheelDateDrag]); a finger
/// that takes hold then also pauses playback.
///
/// It wraps the `WheelCanvas` directly, so the detector has the canvas's own
/// box, and builds the geometry from that box at event time (D5b). A finger
/// landing on the wheel also stops a running snap (ZOD-WHL-019).
///
/// With keyboard focus, Left and Right turn the wheel one degree and Shift ten
/// (ZOD-WHL-012, WH-10), as the selected mode says ([WheelController.turnBy]);
/// Left is counter-clockwise, in either language. A mouse press on the wheel
/// gives it focus, a touch does not.
///
/// For a screen reader (ZOD-WHL-013, WH-10, NFR-X2) the wheel is one node: a
/// label, the position under the pointer as its value, the drag mode's hint,
/// and four custom actions that turn it 1° or 10° either way through the same
/// [WheelController.turnBy] as the keys.
class WheelDragSurface extends ConsumerStatefulWidget {
  /// A drag surface over [child], the canvas drawn with [proportions].
  const WheelDragSurface({
    super.key,
    required this.proportions,
    required this.child,
  });

  /// The table the canvas is drawn with.
  final WheelProportions proportions;

  /// The canvas.
  final Widget child;

  @override
  ConsumerState<WheelDragSurface> createState() => _WheelDragSurfaceState();
}

class _WheelDragSurfaceState extends ConsumerState<WheelDragSurface> {
  // Whether the current gesture may turn the wheel, and where it took hold.
  bool _allowed = false;
  WheelDragAnchor? _anchor;
  WheelDateDrag? _dateDrag;
  final FocusNode _focus = FocusNode(debugLabel: 'wheel');
  bool _showRing = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_syncRing);
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _focus.removeListener(_syncRing);
    _focus.dispose();
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode _) => _syncRing();

  // The ring shows for keyboard focus only (D7): a touch or a mouse click in
  // touch mode leaves it hidden.
  void _syncRing() {
    final show =
        _focus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (show != _showRing) setState(() => _showRing = show);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowLeft &&
        key != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final degrees = keyboard.isShiftPressed ? 10 : 1;
    ref
        .read(wheelStateProvider.notifier)
        .turnBy(key == LogicalKeyboardKey.arrowLeft ? degrees : -degrees);
    return KeyEventResult.handled;
  }

  // A mouse press on the wheel gives it the keyboard; a touch leaves focus
  // (and an open date field) alone. After leaveTextField, so a typed date is
  // applied before the field loses focus.
  void _takeFocusForMouse(DragStartDetails details) {
    if (details.kind == PointerDeviceKind.mouse) _focus.requestFocus();
  }

  WheelGeometry _geometry() =>
      WheelGeometry.fit(context.size ?? Size.zero, widget.proportions);

  WheelDragAnchor _anchorAt(Offset point, WheelGeometry g) => WheelDragAnchor(
    touchAngle: touchAngle(point, g.center),
    pointerLongitude: ref.read(wheelStateProvider).pointerLongitude,
  );

  WheelDateDrag _dateDragAt(Offset point, WheelGeometry g) => WheelDateDrag(
    touchAngle: touchAngle(point, g.center),
    moment: ref.read(wheelStateProvider).moment,
  );

  // Whether a finger landing at [point] may take the gesture (D4, D7), in
  // either mode: on the wheel.
  bool _startsInside(Offset point) => wheelDragStartsAt(point, _geometry());

  void _start(DragStartDetails details) {
    final g = _geometry();
    final point = details.localPosition;
    _anchor = null;
    _dateDrag = null;
    _allowed = _startsInside(point);
    if (!_allowed) return;
    final controller = ref.read(wheelStateProvider.notifier);
    // Before the anchor is read, and in the dead zone too: the finger holds
    // the wheel.
    controller.cancelSnap();
    if (ref.read(wheelStateProvider).dragMode == WheelDragMode.changeDate) {
      // A typed date is applied first, then any typed or rejected text is
      // dropped (a reset), so the field follows the dragged moment (D7); the
      // drag stops playback (D5).
      leaveTextField();
      _takeFocusForMouse(details);
      controller
        ..goToMoment(ref.read(wheelStateProvider).moment)
        ..pause();
      if (!inDeadZone(point, g)) _dateDrag = _dateDragAt(point, g);
      return;
    }
    _takeFocusForMouse(details);
    if (!inDeadZone(point, g)) _anchor = _anchorAt(point, g);
  }

  void _update(DragUpdateDetails details) {
    if (!_allowed) return;
    final g = _geometry();
    final point = details.localPosition;
    if (inDeadZone(point, g)) return;
    if (ref.read(wheelStateProvider).dragMode == WheelDragMode.changeDate) {
      final drag = _dateDrag ??= _dateDragAt(point, g);
      ref
          .read(wheelStateProvider.notifier)
          .setMoment(drag.momentFor(touchAngle(point, g.center)));
      return;
    }
    final anchor = _anchor ??= _anchorAt(point, g);
    ref
        .read(wheelStateProvider.notifier)
        .setPointerLongitude(anchor.longitudeFor(touchAngle(point, g.center)));
  }

  void _end() {
    _allowed = false;
    _anchor = null;
    _dateDrag = null;
  }

  @override
  Widget build(BuildContext context) {
    // A mode change takes the wheel out of the finger's hands (D7).
    ref.listen(wheelStateProvider.select((s) => s.dragMode), (_, _) => _end());
    return _WheelSemantics(
      child: Focus(
        key: const Key('wheel-focus'),
        focusNode: _focus,
        onKeyEvent: _onKey,
        child: _gestures(),
      ),
    );
  }

  Widget _gestures() {
    final detector = RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _WheelPanRecognizer:
            GestureRecognizerFactoryWithHandlers<_WheelPanRecognizer>(
              () => _WheelPanRecognizer(_startsInside),
              (r) {
                r
                  ..dragStartBehavior = DragStartBehavior.down
                  ..onStart = _start
                  ..onUpdate = _update
                  ..onEnd = ((_) => _end())
                  ..onCancel = _end;
              },
            ),
      },
      child: widget.child,
    );
    // The canvas alone sizes the stack; the ring fills that box.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        detector,
        if (_showRing)
          Positioned.fill(
            child: WheelFocusRing(proportions: widget.proportions),
          ),
      ],
    );
  }
}

/// A pan that takes the gesture the moment a single finger lands on the wheel
/// (ZOD-WHL-010, review I1): without it a vertical scroll parent (18 px of
/// slop) beats a plain pan (36 px) and the wheel cannot be turned from the
/// sides of the disc. A touch outside the disc is refused, so the page
/// scrolls from beside the wheel, and a second finger is refused so it cannot
/// move the anchor the first one set.
final class _WheelPanRecognizer extends PanGestureRecognizer {
  _WheelPanRecognizer(this._startsInside);

  final bool Function(Offset localPosition) _startsInside;
  int? _active;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      _active == null &&
      _startsInside(event.localPosition) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _active = event.pointer;
    resolve(GestureDisposition.accepted);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _active = null;
    super.didStopTrackingLastPointer(pointer);
  }
}

/// The wheel's one semantics node (ZOD-WHL-013): label, value (the sign,
/// degree and minute under the pointer, from the same source as the readout),
/// the drag mode's hint, and the four turn actions.
///
/// Not a live region: the value changes on every frame of a drag. The actions
/// call [WheelController.turnBy], so they follow the drag mode, clamp and
/// pause playback exactly as the arrow keys do; counter-clockwise is positive.
class _WheelSemantics extends ConsumerWidget {
  const _WheelSemantics({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pointer = ref.watch(
      wheelStateProvider.select((s) => s.pointerLongitude),
    );
    final mode = ref.watch(wheelStateProvider.select((s) => s.dragMode));
    final l10n = ZodiannLocalizations.of(context);
    final position = ZodiacPosition.fromLongitude(pointer);
    void turn(int degrees) =>
        ref.read(wheelStateProvider.notifier).turnBy(degrees);
    return Semantics(
      label: l10n.wheelSemanticsLabel,
      value: l10n.wheelSemanticsValue(
        l10n.signName(position.sign),
        position.degree,
        position.minute,
      ),
      hint: mode == WheelDragMode.rotateWheel
          ? l10n.wheelDragRotateHint
          : l10n.wheelDragChangeDateHint,
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.wheelActionCcw1): () => turn(1),
        CustomSemanticsAction(label: l10n.wheelActionCcw10): () => turn(10),
        CustomSemanticsAction(label: l10n.wheelActionCw1): () => turn(-1),
        CustomSemanticsAction(label: l10n.wheelActionCw10): () => turn(-10),
      },
      child: child,
    );
  }
}
