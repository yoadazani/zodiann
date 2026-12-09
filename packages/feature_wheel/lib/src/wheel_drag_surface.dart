import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
      controller
        ..goToMoment(ref.read(wheelStateProvider).moment)
        ..pause();
      if (!inDeadZone(point, g)) _dateDrag = _dateDragAt(point, g);
      return;
    }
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
    return RawGestureDetector(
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
