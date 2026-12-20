import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Where a [SettingsRow]'s control goes (MASTER §9, `settings.html`).
enum SettingsControlPlacement {
  /// Beside the label at every width: a read-only value or a button. On a
  /// narrow row the control is capped so the label keeps room, and its text
  /// wraps.
  end,

  /// Beside the label, except that on a phone, or whenever it would leave the
  /// label under [SettingsRow.minLabelWidth], it goes below the label at the
  /// row's full width: a segmented control.
  endBelowOnPhone,
}

/// One Settings row: the label and an optional hint at the start, the control
/// at the end (kit `.set-row`).
///
/// The row draws no rule of its own: `SettingsPanel` draws the hairlines
/// between rows. Padding is the layout's panel padding across and 16 down
/// (12 on a phone). The gap between the label and the control, beside or
/// below, is 16 (the kit's row gap).
///
/// **Touch targets.** The row never shrinks its control: it keeps the
/// control's own size (a Zodiann control is at least 44 × 44) and is at least
/// as tall as it. The row's padding keeps two rows' controls at least 24
/// apart, above the 8 the design requires between touch targets.
class SettingsRow extends StatelessWidget {
  /// A row with a [label], an optional [hint] and a [control].
  const SettingsRow({
    super.key,
    required this.label,
    this.hint,
    required this.control,
    this.placement = SettingsControlPlacement.end,
    this.danger = false,
  });

  /// The label (500).
  final String label;

  /// A quieter line under the label (12, `text-2`).
  final String? hint;

  /// The control.
  final Widget control;

  /// Where the control goes.
  final SettingsControlPlacement placement;

  /// A destructive row: the label takes the `danger` colour (kit
  /// `.set-row.danger b`).
  final bool danger;

  /// The room the label keeps beside the control, below which a control that
  /// can move goes below the label.
  static const double minLabelWidth = 120;

  /// The gap between the label and the control.
  static const double gap = ZodiannSpace.s4;

  @override
  Widget build(BuildContext context) {
    final layout = ZodiannLayout.of(context);
    final phone = layout == ZodiannLayout.phone;
    final labelColumn = SettingsLabel(label: label, hint: hint, danger: danger);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: layout.panelPadding,
        vertical: phone ? ZodiannSpace.s3 : ZodiannSpace.s4,
      ),
      child: _SettingsRowLayout(
        placement: placement,
        phone: phone,
        textDirection: Directionality.of(context),
        children: [labelColumn, control],
      ),
    );
  }
}

/// A label with an optional hint under it: the start side of a [SettingsRow]
/// and the title of a `SettingsBlock` (kit `.lbl`).
class SettingsLabel extends StatelessWidget {
  /// A [label] with an optional [hint]; [danger] tints the label.
  const SettingsLabel({
    super.key,
    required this.label,
    this.hint,
    this.danger = false,
  });

  /// The label (14, 500).
  final String label;

  /// The hint under it (12, `text-2`).
  final String? hint;

  /// Whether the label takes the `danger` colour.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    return Column(
      key: const ValueKey('settings-row-label'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: styles.body.copyWith(
            fontWeight: FontWeight.w500,
            color: danger ? s.danger : s.text,
          ),
        ),
        if (hint != null)
          Text(
            hint!,
            style: styles.label.copyWith(
              fontWeight: FontWeight.w400,
              color: s.text2,
            ),
          ),
      ],
    );
  }
}

class _SettingsRowLayout extends MultiChildRenderObjectWidget {
  const _SettingsRowLayout({
    required this.placement,
    required this.phone,
    required this.textDirection,
    required super.children,
  });

  final SettingsControlPlacement placement;
  final bool phone;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSettingsRow(placement, phone, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSettingsRow renderObject,
  ) {
    renderObject
      ..placement = placement
      ..phone = phone
      ..textDirection = textDirection;
  }
}

class _RowParentData extends ContainerBoxParentData<RenderBox> {}

/// Lays out the label (child 0) and the control (child 1).
///
/// A `Row` of an `Expanded` and a `Flexible` would split the free space
/// equally, and the choice between beside and below needs the control's
/// natural width, so the row measures the control first (loosely) and gives
/// the label exactly the remainder (the kit's `.lbl { flex: 1 }`).
///
/// A control that must stay beside the label ([SettingsControlPlacement.end])
/// is capped so the label keeps [SettingsRow.minLabelWidth], but only when it
/// can shrink that far: if its minimum intrinsic width is larger (a button,
/// whose label never wraps), it goes below the label at the full width instead
/// of having its text cut. The cap is never under 44, the touch target.
///
/// With unbounded width the row takes its natural (maximum intrinsic) width.
class _RenderSettingsRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowParentData> {
  _RenderSettingsRow(this._placement, this._phone, this._textDirection);

  SettingsControlPlacement _placement;
  set placement(SettingsControlPlacement value) {
    if (_placement == value) return;
    _placement = value;
    markNeedsLayout();
  }

  bool _phone;
  set phone(bool value) {
    if (_phone == value) return;
    _phone = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _label => firstChild!;
  RenderBox get _control => childAfter(firstChild!)!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowParentData) {
      child.parentData = _RowParentData();
    }
  }

  double _availableWidth(BoxConstraints constraints) =>
      constraints.hasBoundedWidth
      ? constraints.maxWidth
      : computeMaxIntrinsicWidth(double.infinity);

  // The widest a control that stays beside the label may be.
  double _cap(double max) => math.max(
    math.min(max, ZodiannSize.minTouchTarget),
    max - SettingsRow.gap - SettingsRow.minLabelWidth,
  );

  // The control's loose constraints for the first measurement.
  BoxConstraints _probe(double max) => BoxConstraints(
    maxWidth: _placement == SettingsControlPlacement.end ? _cap(max) : max,
  );

  // Whether the control goes below the label, given its measured [natural]
  // size under [_probe].
  bool _stacks(double max, Size natural) {
    switch (_placement) {
      case SettingsControlPlacement.end:
        return _control.getMinIntrinsicWidth(double.infinity) > _cap(max);
      case SettingsControlPlacement.endBelowOnPhone:
        return _phone ||
            max - SettingsRow.gap - natural.width < SettingsRow.minLabelWidth;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final max = _availableWidth(constraints);
    final natural =
        _placement == SettingsControlPlacement.endBelowOnPhone && _phone
        ? Size.zero
        : _control.getDryLayout(_probe(max));
    if (_stacks(max, natural)) {
      final label = _label.getDryLayout(BoxConstraints.tightFor(width: max));
      final control = _control.getDryLayout(
        BoxConstraints.tightFor(width: max),
      );
      return constraints.constrain(
        Size(max, label.height + SettingsRow.gap + control.height),
      );
    }
    final label = _label.getDryLayout(
      BoxConstraints.tightFor(width: max - SettingsRow.gap - natural.width),
    );
    return constraints.constrain(
      Size(max, math.max(label.height, natural.height)),
    );
  }

  @override
  void performLayout() {
    final max = _availableWidth(constraints);
    final stackedOnPhone =
        _placement == SettingsControlPlacement.endBelowOnPhone && _phone;
    var stacked = stackedOnPhone;
    if (!stackedOnPhone) {
      _control.layout(_probe(max), parentUsesSize: true);
      stacked = _stacks(max, _control.size);
    }
    final labelParent = _label.parentData! as _RowParentData;
    final controlParent = _control.parentData! as _RowParentData;
    if (stacked) {
      _label.layout(BoxConstraints.tightFor(width: max), parentUsesSize: true);
      _control.layout(
        BoxConstraints.tightFor(width: max),
        parentUsesSize: true,
      );
      labelParent.offset = Offset.zero;
      controlParent.offset = Offset(0, _label.size.height + SettingsRow.gap);
      size = constraints.constrain(
        Size(max, _label.size.height + SettingsRow.gap + _control.size.height),
      );
      return;
    }
    final controlWidth = _control.size.width;
    final labelWidth = max - SettingsRow.gap - controlWidth;
    _label.layout(
      BoxConstraints.tightFor(width: labelWidth),
      parentUsesSize: true,
    );
    final height = math.max(_label.size.height, _control.size.height);
    size = constraints.constrain(Size(max, height));
    final ltr = _textDirection == TextDirection.ltr;
    labelParent.offset = Offset(
      ltr ? 0 : max - labelWidth,
      (height - _label.size.height) / 2,
    );
    controlParent.offset = Offset(
      ltr ? max - controlWidth : 0,
      (height - _control.size.height) / 2,
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  // The narrowest the row can be without overflowing: a control that may go
  // below the label needs only the wider of the two; one that stays beside it
  // needs both and the gap.
  @override
  double computeMinIntrinsicWidth(double height) {
    final label = _label.getMinIntrinsicWidth(height);
    final control = _control.getMinIntrinsicWidth(height);
    return _placement == SettingsControlPlacement.end
        ? label + SettingsRow.gap + control
        : math.max(label, control);
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _label.getMaxIntrinsicWidth(height) +
      SettingsRow.gap +
      _control.getMaxIntrinsicWidth(height);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
