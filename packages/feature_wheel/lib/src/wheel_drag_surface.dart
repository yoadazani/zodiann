import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'geometry/wheel_drag.dart';
import 'geometry/wheel_geometry.dart';
import 'geometry/wheel_proportions.dart';
import 'state/wheel_state.dart';

/// Turns the wheel by dragging it (ZOD-WHL-010, WH-8): the longitude under
/// the finger stays under it (D2).
///
/// It wraps the `WheelCanvas` directly, so the detector has the canvas's own
/// box, and builds the geometry from that box at event time (D5b). It acts
/// only in rotate-wheel mode; change-date mode is ZOD-WHL-011.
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

  WheelGeometry _geometry() =>
      WheelGeometry.fit(context.size ?? Size.zero, widget.proportions);

  WheelDragAnchor _anchorAt(Offset point, WheelGeometry g) => WheelDragAnchor(
    touchAngle: touchAngle(point, g.center),
    pointerLongitude: ref.read(wheelStateProvider).pointerLongitude,
  );

  void _start(DragStartDetails details) {
    final g = _geometry();
    final point = details.localPosition;
    _anchor = null;
    _allowed =
        ref.read(wheelStateProvider).dragMode == WheelDragMode.rotateWheel &&
        wheelDragStartsAt(point, g);
    if (_allowed && !inDeadZone(point, g)) _anchor = _anchorAt(point, g);
  }

  void _update(DragUpdateDetails details) {
    if (!_allowed) return;
    final g = _geometry();
    final point = details.localPosition;
    if (inDeadZone(point, g)) return;
    final anchor = _anchor ??= _anchorAt(point, g);
    ref
        .read(wheelStateProvider.notifier)
        .setPointerLongitude(anchor.longitudeFor(touchAngle(point, g.center)));
  }

  void _end() {
    _allowed = false;
    _anchor = null;
  }

  @override
  Widget build(BuildContext context) {
    // A mode change takes the wheel out of the finger's hands (D7).
    ref.listen(wheelStateProvider.select((s) => s.dragMode), (_, _) => _end());
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: _start,
      onPanUpdate: _update,
      onPanEnd: (_) => _end(),
      onPanCancel: _end,
      child: widget.child,
    );
  }
}
