import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../icons/zodiann_icon.dart';
import '../icons/zodiann_icon_data.dart';
import '../icons/zodiann_icons.g.dart';
import '../theme/tokens/zodiann_dimensions.dart';
import '../theme/tokens/zodiann_states.dart';
import '../theme/zodiann_surfaces.dart';
import '../theme/zodiann_text_styles.dart';
import 'zodiann_pressable.dart';

/// The text, date and number input (MASTER.md §10 "Inputs"; kit.css `.field`
/// and `.input`): a label above a 40 px field on `bg-raised` with a `line`
/// border, an optional leading icon in `text-3`, and four treatments.
///
/// - **Focus** (mouse or keyboard): `accent` border plus a 3 px `accent-soft`
///   halo painted outside the box, so the layout does not change.
/// - **Error:** [errorText] switches on a `danger` border, a 3 px `danger-soft`
///   halo and a message row under the field (16 px alert icon, 12 px `danger`
///   text) that says how to fix the value (NFR-R2). Colour is never the only
///   signal (NFR-X4). A blank [errorText] asserts; a disabled field ignores it.
/// - **Disabled:** the input box at 45 % opacity, not focusable, not editable;
///   the label keeps full strength.
///
/// The widget parses and validates nothing: the caller decides when a value is
/// invalid and passes the message. Any text typed or pasted is accepted without
/// throwing (unpaired surrogates are dropped); a value the caller puts in the
/// controller directly is the caller's to keep well-formed.
///
/// A tap on the label, or in the gap beneath it, focuses the field (as an HTML
/// `label`). [ltr] is for dates and numbers (L-7): the value is laid out left
/// to right and starts at the physical left even in a Hebrew layout.
class ZodiannTextField extends StatefulWidget {
  /// A field with its visible, localized [label].
  // Not const: the blank-message assert needs `trim()`; labels are localized at
  // run time, so a field is never a constant anyway.
  ZodiannTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.leadingIcon,
    this.onLeadingIconTap,
    this.leadingIconSemanticLabel,
    this.hintText,
    this.errorText,
    this.enabled = true,
    this.ltr = false,
    this.inputWidth,
    this.trailing,
    this.errorUnderInputOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.inline = false,
  }) : assert(
         errorText == null || errorText.trim().isNotEmpty,
         'errorText must not be blank: an error always explains itself',
       ),
       assert(
         !inline || trailing == null,
         'an inline field has no control beside it',
       ),
       assert(
         onLeadingIconTap == null || leadingIcon != null,
         'onLeadingIconTap needs a leadingIcon',
       ),
       assert(
         onLeadingIconTap == null ||
             (leadingIconSemanticLabel != null &&
                 leadingIconSemanticLabel.trim().isNotEmpty),
         'a tappable leading icon needs a leadingIconSemanticLabel',
       );

  /// The label above the field, always visible.
  final String label;

  /// The text being edited; null means the field owns one.
  final TextEditingController? controller;

  /// The field's focus node; null means the field owns one.
  final FocusNode? focusNode;

  /// An optional 16 px icon in `text-3` before the value.
  final ZodiannIconData? leadingIcon;

  /// Makes the leading icon a button (ZOD-WHL-014: the calendar icon of a date
  /// field opens a picker). Null keeps the icon decorative: excluded from
  /// semantics, a tap on it focuses the field.
  ///
  /// The hit area is the box's full height (the 40 px box does not grow) by
  /// 44 px ([ZodiannSize.minTouchTarget]), from the box's edge. The icon stays
  /// where the kit draws it; the value starts 8 px further along than without
  /// a handler (a design note: the kit has no tappable icon).
  final VoidCallback? onLeadingIconTap;

  /// What a screen reader says for the tappable leading icon; required with
  /// [onLeadingIconTap].
  final String? leadingIconSemanticLabel;

  /// The placeholder shown in `text-3` while the field is empty.
  final String? hintText;

  /// Non-null turns on the error state and shows this message.
  final String? errorText;

  /// False dims the input to 45 % and makes it inert.
  final bool enabled;

  /// Lay the value out left to right, start-aligned (L-7: dates and numbers).
  final bool ltr;

  /// A fixed width for the input box alone, at the start edge; the label and
  /// the error message keep the field's full width (the component sheet's
  /// 120 px Cells field, kit.css `width: 120px` on `.input`). Null fills.
  final double? inputWidth;

  /// A control at the end of the input box, such as a button, with its centre
  /// level with the box's at any text scale; the error message goes under
  /// both. The row is as tall as the taller of the two, and the gap under the
  /// label assumes a [ZodiannSize.minTouchTarget] high control, so the box
  /// stays in line with its neighbours'.
  ///
  /// The box takes [inputWidth], or the width the control leaves. With
  /// [inputWidth] and no error the field is only as wide as what it holds.
  final Widget? trailing;

  /// With a [trailing] control and no [inputWidth], keeps the error message
  /// under the box alone, at the box's width, instead of under both. The
  /// control stays level with the box. Off: under both (ZOD-SQR-020).
  final bool errorUnderInputOnly;

  /// The soft keyboard to show.
  final TextInputType? keyboardType;

  /// The keyboard's action key.
  final TextInputAction? textInputAction;

  /// Formatters applied to every edit.
  final List<TextInputFormatter>? inputFormatters;

  /// Called with the new text after every edit.
  final ValueChanged<String>? onChanged;

  /// Called with the text when the action key is pressed.
  final ValueChanged<String>? onSubmitted;

  /// Focus the field when first built.
  final bool autofocus;

  /// An input that sits inside a row (the Saved squares rename, kit.css
  /// `.item .input`): the visible label and its gap are not drawn and the box
  /// is [ZodiannSize.inlineField] high. [label] is still the field's semantics
  /// label, so the caller passes one that names the subject. Not for use with
  /// [trailing].
  final bool inline;

  /// Identifies the drawn input box in tests (40 px; 36 when [inline]).
  @visibleForTesting
  static const Key inputBoxKey = ValueKey<String>('zodiann-text-field-box');

  @override
  State<ZodiannTextField> createState() => _ZodiannTextFieldState();
}

class _ZodiannTextFieldState extends State<ZodiannTextField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  final GlobalKey<EditableTextState> _editableKey =
      GlobalKey<EditableTextState>();
  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);

  TextEditingController? _ownedController;
  FocusNode? _ownedNode;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());
  FocusNode get _focusNode => widget.focusNode ?? (_ownedNode ??= FocusNode());

  /// The leading cell of the row: the decorative icon and its gap, or, when
  /// [ZodiannTextField.onLeadingIconTap] is set, a 44 px wide button that takes
  /// the row's start padding too (so it reaches the box's edge) and holds the
  /// icon where the kit draws it.
  List<Widget> _leading(ZodiannSurfaces s) {
    final icon = ZodiannIcon(
      widget.leadingIcon!,
      size: ZodiannSize.iconSmall,
      color: s.text3,
    );
    final onTap = widget.onLeadingIconTap;
    if (onTap == null) {
      return [
        ExcludeSemantics(child: icon),
        const SizedBox(width: ZodiannSpace.s2),
      ];
    }
    return [
      SizedBox(
        height: ZodiannSize.control,
        // Excluded from semantics: the field merges its label and value into
        // one node, so a nested button would only add noise to its label. A
        // screen reader gets the action on the field itself (a custom action,
        // see build).
        child: ExcludeSemantics(
          child: ZodiannPressable(
            onPressed: widget.enabled ? onTap : null,
            semanticLabel: widget.leadingIconSemanticLabel!,
            slotAlignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: ZodiannSpace.s3),
              child: icon,
            ),
          ),
        ),
      ),
    ];
  }

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableKey;
  @override
  bool get forcePressEnabled => false;
  @override
  bool get selectionEnabled => widget.enabled;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(ZodiannTextField old) {
    super.didUpdateWidget(old);
    if (old.enabled && !widget.enabled && _focusNode.hasFocus) {
      _focusNode.unfocus();
    }
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownedNode)!.removeListener(_onFocus);
      if (old.focusNode != null && widget.focusNode == null) {
        // Moving from a supplied node to an owned one: nothing to dispose.
      } else if (old.focusNode == null && widget.focusNode != null) {
        _ownedNode?.dispose();
        _ownedNode = null;
      }
      _focusNode.addListener(_onFocus);
    }
    if (old.controller == null && widget.controller != null) {
      _ownedController?.dispose();
      _ownedController = null;
    }
  }

  @override
  void dispose() {
    (widget.focusNode ?? _ownedNode)?.removeListener(_onFocus);
    _ownedNode?.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  void _focusField() {
    if (!widget.enabled) return;
    _editableKey.currentState?.requestKeyboard();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final t = theme.extension<ZodiannTextStyles>()!;
    final enabled = widget.enabled;
    final error = enabled ? widget.errorText : null;
    final focused = enabled && _focusNode.hasFocus;

    final Color borderColor = error != null
        ? s.danger
        : focused
        ? s.accent
        : s.line;
    final Color? haloColor = error != null
        ? s.dangerSoft
        : focused
        ? s.accentSoft
        : null;

    final valueStyle = t.body.copyWith(color: s.text);
    final textDirection = widget.ltr ? TextDirection.ltr : null;

    Widget editable = EditableText(
      key: _editableKey,
      controller: _controller,
      focusNode: _focusNode,
      style: valueStyle,
      cursorColor: s.accent,
      backgroundCursorColor: s.line,
      selectionColor: s.accentLine,
      selectionControls: _selectionControls(theme.platform),
      contextMenuBuilder: (context, state) =>
          AdaptiveTextSelectionToolbar.editableText(editableTextState: state),
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      // The sanitizer runs last, so a caller formatter that splits a surrogate
      // pair cannot leave half of it.
      inputFormatters: [...?widget.inputFormatters, _wellFormedText],
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      autofocus: enabled && widget.autofocus,
      readOnly: !enabled,
      autocorrect: false,
      enableSuggestions: false,
      maxLines: 1,
      textDirection: textDirection,
      textAlign: TextAlign.start,
      scrollPadding: const EdgeInsets.all(ZodiannSpace.s5),
      rendererIgnoresPointer: true,
    );
    if (widget.hintText != null) {
      final hintLine = Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          widget.hintText!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textDirection: textDirection,
          style: valueStyle.copyWith(color: s.text3),
        ),
      );
      final hint = Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            // L-7: a number hint starts at the physical left.
            child: widget.ltr
                ? Directionality(
                    textDirection: TextDirection.ltr,
                    child: hintLine,
                  )
                : hintLine,
          ),
        ),
      );
      editable = Stack(
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) =>
                value.text.isEmpty ? hint : const SizedBox.shrink(),
          ),
          editable,
        ],
      );
    }
    editable = ExcludeFocus(excluding: !enabled, child: editable);

    Widget input = DecoratedBox(
      key: ZodiannTextField.inputBoxKey,
      decoration: BoxDecoration(
        color: s.bgRaised,
        borderRadius: ZodiannRadius.control,
        border: Border.all(color: borderColor, width: ZodiannSize.hairline),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: widget.inline
              ? ZodiannSize.inlineField
              : ZodiannSize.control,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: widget.onLeadingIconTap == null ? ZodiannSpace.s3 : 0,
              end: ZodiannSpace.s3,
            ),
            child: Row(
              children: [
                if (widget.leadingIcon != null) ..._leading(s),
                Expanded(child: editable),
              ],
            ),
          ),
        ),
      ),
    );
    // The whole drawn box is the tap target (padding, icon and the 9 px above
    // and below the text line included), as Material wraps its decorator.
    input = IgnorePointer(
      ignoring: !enabled,
      child: _gestures.buildGestureDetector(
        behavior: HitTestBehavior.translucent,
        child: input,
      ),
    );
    if (!enabled) {
      input = Opacity(
        opacity: ZodiannStates.fieldDisabledOpacity,
        child: input,
      );
    }
    input = MouseRegion(
      cursor: enabled ? SystemMouseCursors.text : SystemMouseCursors.basic,
      child: input,
    );
    if (haloColor != null) {
      input = CustomPaint(
        painter: ZodiannFieldHaloPainter(
          color: haloColor,
          width: ZodiannSize.fieldHalo,
          radius: ZodiannRadius.control.topLeft.x,
        ),
        child: input,
      );
    }
    final trailing = widget.trailing;
    if (widget.inputWidth != null && trailing == null) {
      input = Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(width: widget.inputWidth, child: input),
      );
    }

    final hintParts = [?widget.hintText, ?error];
    final labelStyle = t.label.copyWith(color: s.text2);

    // One node for the box: its label, hint, value and the icon's action.
    Widget fieldNode(Widget child) => MergeSemantics(
      child: Semantics(
        container: true,
        label: widget.label,
        hint: hintParts.isEmpty ? null : hintParts.join('. '),
        enabled: enabled,
        customSemanticsActions: widget.onLeadingIconTap != null && enabled
            ? {
                CustomSemanticsAction(label: widget.leadingIconSemanticLabel!):
                    widget.onLeadingIconTap!,
              }
            : null,
        child: child,
      ),
    );

    // Only as wide as the box and the control, when both have a width.
    final fitted =
        trailing != null && widget.inputWidth != null && error == null;
    final Widget label = widget.inline
        ? const SizedBox.shrink()
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Outside the field's node, this would be a tappable node of its own.
            excludeFromSemantics: trailing != null,
            onTap: _focusField,
            child: Padding(
              padding: EdgeInsets.only(
                // Beside a control the row is that much taller above the box.
                bottom: trailing == null
                    ? ZodiannSize.fieldGap
                    : ZodiannSize.fieldGap - ZodiannSize.fieldSlotInset,
              ),
              child: ExcludeSemantics(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: fitted ? 1 : null,
                  child: Text(widget.label, style: labelStyle),
                ),
              ),
            ),
          );

    final Widget? errorBlock = error == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: ZodiannSize.fieldGap),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: ZodiannIcon(
                      ZodiannIcons.alert,
                      size: ZodiannSize.iconSmall,
                      color: s.danger,
                    ),
                  ),
                  const SizedBox(width: ZodiannSize.fieldGap),
                  Expanded(
                    child: Text(
                      error,
                      style: t.label.copyWith(
                        color: s.danger,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
    final errorBesideBox =
        error != null &&
        trailing != null &&
        widget.errorUnderInputOnly &&
        widget.inputWidth == null;

    return Column(
      crossAxisAlignment: fitted
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (trailing == null)
          fieldNode(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [label, input],
            ),
          )
        else if (errorBesideBox) ...[
          label,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: ZodiannSpace.s2,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The slot is taller than the box: the box sits its inset
                    // down, so the control is level with it.
                    Padding(
                      padding: const EdgeInsets.only(
                        top: ZodiannSize.fieldSlotInset,
                      ),
                      child: fieldNode(input),
                    ),
                    errorBlock!,
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ] else ...[
          label,
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: ZodiannSpace.s2,
            children: [
              if (widget.inputWidth == null)
                Expanded(child: fieldNode(input))
              else
                SizedBox(width: widget.inputWidth, child: fieldNode(input)),
              trailing,
            ],
          ),
        ],
        if (error != null && !errorBesideBox) errorBlock!,
      ],
    );
  }

  /// Controls that draw draggable handles. The "Handle" variants are for use
  /// with a [contextMenuBuilder] (supplied above). iOS gets Material's round
  /// handles: Cupertino's need `cupertino_ui` as a direct dependency, which is
  /// an owner decision (ZOD-UI-005 review, finding I1).
  TextSelectionControls _selectionControls(TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.android ||
        TargetPlatform.fuchsia ||
        TargetPlatform.iOS => materialTextSelectionHandleControls,
        TargetPlatform.macOS ||
        TargetPlatform.linux ||
        TargetPlatform.windows => desktopTextSelectionHandleControls,
      };
}

/// Removes unpaired UTF-16 surrogates from every edit. The engine's text
/// layout throws on ill-formed text, and pasted text can contain a lone
/// surrogate; an input must never crash on what is typed or pasted (NFR-R2).
const TextInputFormatter _wellFormedText = _WellFormedTextFormatter();

final class _WellFormedTextFormatter extends TextInputFormatter {
  const _WellFormedTextFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (_isWellFormed(text)) return newValue;
    final kept = StringBuffer();
    var removedBeforeBase = 0;
    var removedBeforeExtent = 0;
    final units = text.codeUnits;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      final isHigh = u >= 0xD800 && u <= 0xDBFF;
      final isLow = u >= 0xDC00 && u <= 0xDFFF;
      final pairedHigh = isHigh && i + 1 < units.length && _isLow(units[i + 1]);
      final pairedLow = isLow && i > 0 && _isHigh(units[i - 1]);
      if ((isHigh && !pairedHigh) || (isLow && !pairedLow)) {
        if (i < newValue.selection.baseOffset) removedBeforeBase++;
        if (i < newValue.selection.extentOffset) removedBeforeExtent++;
      } else {
        kept.writeCharCode(u);
      }
    }
    final clean = kept.toString();
    final selection = newValue.selection.isValid
        ? TextSelection(
            baseOffset: (newValue.selection.baseOffset - removedBeforeBase)
                .clamp(0, clean.length),
            extentOffset:
                (newValue.selection.extentOffset - removedBeforeExtent).clamp(
                  0,
                  clean.length,
                ),
          )
        : newValue.selection;
    return TextEditingValue(text: clean, selection: selection);
  }

  static bool _isHigh(int u) => u >= 0xD800 && u <= 0xDBFF;
  static bool _isLow(int u) => u >= 0xDC00 && u <= 0xDFFF;

  static bool _isWellFormed(String text) {
    final units = text.codeUnits;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (_isHigh(u)) {
        if (i + 1 >= units.length || !_isLow(units[i + 1])) return false;
        i++;
      } else if (_isLow(u)) {
        return false;
      }
    }
    return true;
  }
}

/// Paints the focus and error halo: a ring [width] wide just **outside** the
/// field's box (kit.css `box-shadow: 0 0 0 3px`), so it takes no layout and
/// cannot cover the border. [radius] is the box's corner radius.
final class ZodiannFieldHaloPainter extends CustomPainter {
  /// A halo of [color], [width] px wide, around a box with corner [radius].
  const ZodiannFieldHaloPainter({
    required this.color,
    required this.width,
    required this.radius,
  });

  /// The halo colour (`accent-soft` or `danger-soft`).
  final Color color;

  /// The ring width.
  final double width;

  /// The box's corner radius; the ring's outer radius is this plus [width].
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final inner = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final outer = RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(width),
      Radius.circular(radius + width),
    );
    final ring = Path.combine(
      PathOperation.difference,
      Path()..addRRect(outer),
      Path()..addRRect(inner),
    );
    canvas.drawPath(ring, Paint()..color = color);
  }

  @override
  bool shouldRepaint(ZodiannFieldHaloPainter old) =>
      old.color != color || old.width != width || old.radius != radius;
}
