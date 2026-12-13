import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The two children of a [SquareStickyRow].
enum SquareStickySlot {
  /// The column at the start.
  main,

  /// The column at the end.
  side,
}

/// A main column and a fixed-width column at its end that stays in view while
/// the page scrolls past the main one (ZOD-SQR-020; the kit's sticky details).
///
/// The row is as tall as the taller child, so a short square never clips the
/// details. The side stops [topInset] below the viewport's top and leaves
/// with the row's end. A side that does not fit between [topInset] and
/// [bottomInset] does not stick: its bottom could not be reached.
///
/// It needs a bounded width, and it follows the enclosing vertical
/// `Scrollable`; without one the side stays at the top.
class SquareStickyRow
    extends SlottedMultiChildRenderObjectWidget<SquareStickySlot, RenderBox> {
  /// A row of [main] and, at the end, [side].
  const SquareStickyRow({
    super.key,
    required this.main,
    required this.side,
    required this.sideWidth,
    required this.gap,
    required this.topInset,
    this.bottomInset = 0,
  });

  /// The column at the start, given the width the side and gap leave.
  final Widget main;

  /// The column at the end.
  final Widget side;

  /// The side's width.
  final double sideWidth;

  /// Between the two.
  final double gap;

  /// Where the side stops, from the viewport's top.
  final double topInset;

  /// The system inset under the viewport's bottom.
  final double bottomInset;

  @override
  Iterable<SquareStickySlot> get slots => SquareStickySlot.values;

  @override
  Widget childForSlot(SquareStickySlot slot) => switch (slot) {
    SquareStickySlot.main => main,
    SquareStickySlot.side => side,
  };

  @override
  SlottedContainerRenderObjectMixin<SquareStickySlot, RenderBox>
  createRenderObject(BuildContext context) =>
      _RenderStickyRow()..configure(this, context);

  @override
  void updateRenderObject(
    BuildContext context,
    SlottedContainerRenderObjectMixin<SquareStickySlot, RenderBox> renderObject,
  ) => (renderObject as _RenderStickyRow).configure(this, context);
}

class _RenderStickyRow extends RenderBox
    with SlottedContainerRenderObjectMixin<SquareStickySlot, RenderBox> {
  double _sideWidth = 0;
  double _gap = 0;
  double _topInset = 0;
  double _bottomInset = 0;
  TextDirection _direction = TextDirection.ltr;
  ScrollPosition? _position;

  void configure(SquareStickyRow widget, BuildContext context) {
    final direction = Directionality.of(context);
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (widget.sideWidth != _sideWidth ||
        widget.gap != _gap ||
        direction != _direction) {
      markNeedsLayout();
    }
    if (widget.topInset != _topInset || widget.bottomInset != _bottomInset) {
      _scrolled();
    }
    _sideWidth = widget.sideWidth;
    _gap = widget.gap;
    _direction = direction;
    _topInset = widget.topInset;
    _bottomInset = widget.bottomInset;
    if (position != _position) {
      if (attached) _position?.removeListener(_scrolled);
      _position = position;
      if (attached) _position?.addListener(_scrolled);
      _scrolled();
    }
  }

  void _scrolled() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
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

  RenderBox? get _main => childForSlot(SquareStickySlot.main);
  RenderBox? get _side => childForSlot(SquareStickySlot.side);

  @override
  Iterable<RenderBox> get children => [?_main, ?_side];

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'SquareStickyRow needs a width');
    final width = constraints.maxWidth;
    final main = _main!;
    final side = _side!;
    final mainWidth = math.max(0.0, width - _sideWidth - _gap);
    main.layout(
      BoxConstraints.tightFor(width: mainWidth),
      parentUsesSize: true,
    );
    side.layout(
      BoxConstraints.tightFor(width: _sideWidth),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(width, math.max(main.size.height, side.size.height)),
    );
    final rtl = _direction == TextDirection.rtl;
    (main.parentData! as BoxParentData).offset = Offset(
      rtl ? width - mainWidth : 0,
      0,
    );
    (side.parentData! as BoxParentData).offset = Offset(
      rtl ? 0 : width - _sideWidth,
      0,
    );
  }

  /// How far down the side is drawn: one answer for painting, hit testing and
  /// coordinates.
  double _shift() {
    final position = _position;
    final side = _side;
    if (position == null || !position.hasPixels || side == null) return 0;
    final free = position.viewportDimension - _topInset - _bottomInset;
    if (side.size.height > free) return 0;
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport == null) return 0;
    final top = viewport.getOffsetToReveal(this, 0).offset;
    return clampDouble(
      position.pixels + _topInset - top,
      0,
      size.height - side.size.height,
    );
  }

  Offset _offsetOf(RenderBox child) {
    final offset = (child.parentData! as BoxParentData).offset;
    return child == _side ? offset.translate(0, _shift()) : offset;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + _offsetOf(child));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children) {
      final hit = result.addWithPaintOffset(
        offset: _offsetOf(child),
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = _offsetOf(child);
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }
}
