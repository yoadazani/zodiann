import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

import 'square_view.dart';

/// Tells [state] which part of its child is in view: the child's rectangle
/// seen through the nearest horizontal and vertical scrollables (ZOD-NFR-005).
///
/// The view is read just before the child paints, so the first paint and the
/// first paint after a size change already know it. The scroll positions and
/// the frame's end then ask [state] to repaint, when the view has left what
/// was painted.
class SquareViewTracker extends StatefulWidget {
  /// A tracker of [child] for [state].
  const SquareViewTracker({
    super.key,
    required this.state,
    required this.child,
  });

  /// Where the view is kept.
  final SquareViewState state;

  /// The canvas.
  final Widget child;

  @override
  State<SquareViewTracker> createState() => _SquareViewTrackerState();
}

class _SquareViewTrackerState extends State<SquareViewTracker> {
  final List<ScrollPosition> _positions = [];

  void _attach() {
    final now = <ScrollPosition>[
      for (final axis in Axis.values)
        ?Scrollable.maybeOf(context, axis: axis)?.position,
    ];
    if (_positions.length == now.length &&
        [for (var i = 0; i < now.length; i++) identical(now[i], _positions[i])]
            .every((same) => same)) {
      return;
    }
    _detach();
    _positions.addAll(now);
    for (final p in _positions) {
      p.addListener(_check);
    }
  }

  void _detach() {
    for (final p in _positions) {
      p.removeListener(_check);
    }
    _positions.clear();
  }

  /// The view in the child's pixels, or null if there is no scrollable.
  Rect? _viewRect() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    Rect? view;
    for (final axis in Axis.values) {
      final viewport = Scrollable.maybeOf(
        context,
        axis: axis,
      )?.context.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize || !viewport.attached) {
        continue;
      }
      final seen = MatrixUtils.transformRect(
        viewport.getTransformTo(box),
        Offset.zero & viewport.size,
      );
      view = view?.intersect(seen) ?? seen;
    }
    return view;
  }

  void _check() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    widget.state.update(_viewRect(), Offset.zero & box.size);
  }

  void _onPaint() => widget.state.setSilently(_viewRect());

  @override
  void didUpdateWidget(SquareViewTracker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state, widget.state)) _check();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _attach();
    // The window may have changed size, or a sibling grown: look again once
    // this frame is laid out.
    MediaQuery.maybeOf(context);
    SchedulerBinding.instance.addPostFrameCallback((_) => _check());
    return _Tracker(onPaint: _onPaint, child: widget.child);
  }
}

class _Tracker extends SingleChildRenderObjectWidget {
  const _Tracker({required this.onPaint, super.child});

  final VoidCallback onPaint;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTracker(onPaint);

  @override
  void updateRenderObject(BuildContext context, _RenderTracker renderObject) {
    renderObject.onPaint = onPaint;
  }
}

class _RenderTracker extends RenderProxyBox {
  _RenderTracker(this.onPaint);

  VoidCallback onPaint;

  @override
  void paint(PaintingContext context, Offset offset) {
    onPaint();
    super.paint(context, offset);
  }
}
