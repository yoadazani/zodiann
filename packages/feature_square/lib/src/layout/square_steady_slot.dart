import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A place in a vertical page whose child changes height (the cell details)
/// without moving what the user is looking at (ZOD-SQR-020).
///
/// The correction is made during layout, so no frame shows anything moved.
///
/// With [above], what must stay still is under the slot: the page offset moves
/// by the height change. A shrink can move it no further than the top, so the
/// rest stays as blank space in the slot. Without [above], it is beside the
/// slot: the offset stays, and the slot shrinks only as far as the page can
/// without the offset being clamped.
///
/// A new [resetKey] drops the blank space and takes the child's own height.
/// It needs a [SquareSteadyPage] above it, inside the vertical scroll view.
class SquareSteadySlot extends SingleChildRenderObjectWidget {
  /// A slot around [child].
  const SquareSteadySlot({
    super.key,
    required this.resetKey,
    required this.above,
    required Widget super.child,
  });

  /// What makes the content a new one, such as the view's width.
  final Object resetKey;

  /// Whether what must stay still is under the slot rather than beside it.
  final bool above;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSteadySlot(
    resetKey: resetKey,
    above: above,
    position: Scrollable.maybeOf(context, axis: Axis.vertical)?.position,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSteadySlot)
      ..resetKey = resetKey
      ..above = above
      ..position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
  }
}

/// The content of a vertical scroll view that holds its height while a
/// [SquareSteadySlot] has moved the offset past what the content alone allows,
/// leaving blank space at the bottom until the user scrolls back.
///
/// The scroll view must fill its parent: a shrink-wrapped viewport would give
/// no height to hold.
class SquareSteadyPage extends SingleChildRenderObjectWidget {
  /// A page around [child].
  const SquareSteadyPage({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSteadyPage(
    Scrollable.maybeOf(context, axis: Axis.vertical)?.position,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSteadyPage).position = Scrollable.maybeOf(
      context,
      axis: Axis.vertical,
    )?.position;
  }
}

class _RenderSteadyPage extends RenderProxyBox {
  _RenderSteadyPage(this._position);

  ScrollPosition? _position;

  /// Set by a slot that has moved the offset.
  bool holding = false;

  double _contentHeight = 0;

  set position(ScrollPosition? value) {
    if (value == _position) return;
    if (attached) _position?.removeListener(_scrolled);
    _position = value;
    if (attached) _position?.addListener(_scrolled);
    markNeedsLayout();
  }

  /// Where the view reaches to in the content, or 0 before it has a size.
  double get _reach {
    final position = _position;
    if (position == null ||
        !position.hasPixels ||
        !position.hasViewportDimension) {
      return 0;
    }
    return position.pixels + position.viewportDimension;
  }

  void _scrolled() {
    // Give back the blank space the view no longer reaches. This never clamps
    // the offset.
    if (holding && size.height > math.max(_contentHeight, _reach)) {
      markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(_scrolled);
  }

  @override
  void detach() {
    _position?.removeListener(_scrolled);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    _contentHeight = child.size.height;
    final reach = _reach;
    holding = holding && reach > _contentHeight;
    size = constraints.constrain(
      Size(child.size.width, holding ? reach : _contentHeight),
    );
  }
}

class _RenderSteadySlot extends RenderProxyBox {
  _RenderSteadySlot({
    required this._resetKey,
    required this._above,
    required this._position,
  });

  Object _resetKey;
  bool _above;
  ScrollPosition? _position;

  /// The slot's and the child's heights at the last layout, or null before the
  /// first one under this reset key.
  double? _height;
  double? _childHeight;

  set resetKey(Object value) {
    if (value == _resetKey) return;
    _resetKey = value;
    _height = null;
    markNeedsLayout();
  }

  set above(bool value) {
    if (value == _above) return;
    _above = value;
    _height = null;
    markNeedsLayout();
  }

  set position(ScrollPosition? value) => _position = value;

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    final wanted = child.size.height;
    final held = _height;
    var height = wanted;
    if (held != null) {
      if (wanted == _childHeight) {
        height = held;
      } else {
        height = _correct(held, wanted);
      }
    }
    _height = height;
    _childHeight = wanted;
    size = constraints.constrain(Size(child.size.width, height));
  }

  /// The height to take when the child now wants [wanted] in a slot [held]
  /// high, moving the offset when what must stay still is below.
  double _correct(double held, double wanted) {
    final position = _position;
    if (position == null ||
        !position.hasPixels ||
        !position.hasContentDimensions ||
        !position.hasViewportDimension) {
      return wanted;
    }
    // The page holding this slot, and the slot's top in it as of the previous
    // layout (the parents have not placed their children again yet).
    var top = 0.0;
    RenderObject? node = this;
    while (node != null && node is! _RenderSteadyPage) {
      final data = node.parentData;
      if (data is BoxParentData) top += data.offset.dy;
      node = node.parent;
    }
    if (node is! _RenderSteadyPage) return wanted;
    // What must stay still: the content under the slot, or the slot's row.
    // Below the view it is not on screen, so moving the page would only move
    // what is.
    final still = _above ? top + held : top;
    if (still >= position.pixels + position.viewportDimension) return wanted;

    if (!_above) {
      final room = math.max(0.0, position.maxScrollExtent - position.pixels);
      return math.max(wanted, held - room);
    }
    final move = math.max(wanted - held, -position.pixels);
    position.correctBy(move);
    node.holding = true;
    return held + move;
  }
}
