import 'package:flutter/services.dart' show TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannLayout,
        ZodiannLocalizations,
        ZodiannSegment,
        ZodiannSegmentedControl,
        ZodiannSize,
        ZodiannSpace,
        ZodiannSurfaces,
        ZodiannTextField,
        ZodiannTextStyles;

import '../state/square_derived.dart';
import '../state/square_state.dart';

/// The segments of the size control: the four presets and Custom.
enum SquareSizeChoice {
  /// 9 × 9.
  s9(9),

  /// 13 × 13.
  s13(13),

  /// 17 × 17.
  s17(17),

  /// 21 × 21.
  s21(21),

  /// A custom cell count, typed in the Cells field.
  custom(null);

  const SquareSizeChoice(this.side);

  /// The preset's side, or null for [custom].
  final int? side;

  /// The segment for a preset [side], or null if it is not one.
  static SquareSizeChoice? forSide(int side) {
    for (final choice in values) {
      if (choice.side == side) return choice;
    }
    return null;
  }
}

/// The Square screen's Size control and Cells field (SQ-10, ZOD-SQR-003): a
/// "Size" label over a 9×9 / 13×13 / 17×17 / 21×21 / Custom segmented
/// control, and a "Cells" field that is editable only in Custom (kit
/// `.field` with a `.seg`, then `.custom-in`).
///
/// A custom count is checked when the user presses Enter or leaves the field,
/// never per keystroke (a half-typed number would resize the square and drop
/// the selection). A valid count is rounded up to the next odd-sided full
/// square and the field then shows that rounded count. An invalid one shows
/// how to fix it under the field (NFR-R2), keeps the typed text and leaves
/// the last valid size. A change made elsewhere updates the text unless the
/// user is mid-edit. `SquareControlsPanel` places the two parts itself
/// ([arrange]).
class SquareSizeField extends ConsumerStatefulWidget {
  /// The size control and the Cells field.
  const SquareSizeField({super.key, this.arrange});

  /// Places the Size control and the Cells field in the parent's layout; the
  /// default is a wrapping row of the two.
  final Widget Function(Widget size, Widget cells)? arrange;

  @override
  ConsumerState<SquareSizeField> createState() => _SquareSizeFieldState();
}

class _SquareSizeFieldState extends ConsumerState<SquareSizeField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// The text the state's size gives; the field is mid-edit when it differs.
  String _canonical = '';

  /// Whether the last typed text was rejected.
  bool _failed = false;

  // The kit's `.custom-in` width, in dp (square.html: 92px).
  static const double _cellsWidth = 92;

  SquareState get _state => ref.read(squareStateProvider);

  bool get _custom =>
      squareSizeIsCustom(size: _state.size, customSize: _state.customSize);

  String _format() => squareCellCount(_state.size).toString();

  @override
  void initState() {
    super.initState();
    _canonical = _format();
    _controller.text = _canonical;
    _focus.addListener(_onFocus);
    ref.listenManual(squareStateProvider.select((s) => s.size), (_, _) {
      _syncText();
    });
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Shows the state's count, unless the user has typed something else.
  void _syncText() {
    final next = _format();
    final editing = _controller.text != _canonical;
    _canonical = next;
    if (!editing) _controller.text = next;
  }

  /// Shows the state's count over anything typed, and drops the error.
  void _showCurrent() {
    _canonical = _format();
    _controller.text = _canonical;
    if (mounted && _failed) setState(() => _failed = false);
  }

  void _onFocus() {
    if (_focus.hasFocus) return;
    _commit();
    _syncText();
  }

  /// Applies the typed text if it is a valid, different count.
  void _commit() {
    // A field that is off (a preset is chosen) never applies anything: it
    // unfocuses itself when it is disabled, which can run after the preset.
    if (!_custom) return;
    if (_controller.text == _canonical) {
      if (_failed) setState(() => _failed = false);
      return;
    }
    final parsed = parseSquareCells(_controller.text);
    if (parsed is SquareCellsParsed) {
      ref.read(squareStateProvider.notifier).setCustomCells(parsed.cells);
      _showCurrent();
    } else {
      setState(() => _failed = true);
    }
  }

  void _choose(SquareSizeChoice choice) {
    final notifier = ref.read(squareStateProvider.notifier);
    final side = choice.side;
    if (side == null) {
      notifier.selectCustomSize();
      return;
    }
    // The canonical text first, so a blur that follows finds nothing to apply.
    _canonical = squareCellCount(side).toString();
    _controller.text = _canonical;
    if (_failed) setState(() => _failed = false);
    notifier.selectPresetSize(side);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final labelStyle = theme.extension<ZodiannTextStyles>()!.label.copyWith(
      color: theme.extension<ZodiannSurfaces>()!.text2,
    );
    final size = ref.watch(squareStateProvider.select((s) => s.size));
    final customSize = ref.watch(
      squareStateProvider.select((s) => s.customSize),
    );
    final custom = squareSizeIsCustom(size: size, customSize: customSize);
    final selected = custom
        ? SquareSizeChoice.custom
        : SquareSizeChoice.forSide(size)!;
    // The Size control and the Cells field share one tap region, so the parent
    // may place them apart: a touch tap outside both leaves the Cells field,
    // which applies the typed value (Flutter does not unfocus on a touch tap
    // outside on Android or iOS).
    Widget grouped(Widget child) => TapRegion(
      groupId: this,
      onTapOutside: (_) => _focus.unfocus(),
      child: child,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeControl = grouped(
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: ZodiannSize.stepLabelGap,
            children: [
              Text(l10n.squareSizeLabel, style: labelStyle),
              ZodiannSegmentedControl<SquareSizeChoice>(
                segments: [
                  for (final choice in SquareSizeChoice.values)
                    ZodiannSegment(
                      value: choice,
                      label: choice.side == null
                          ? l10n.squareSizeCustom
                          : '${choice.side}×${choice.side}',
                    ),
                ],
                value: selected,
                onChanged: _choose,
                semanticLabel: l10n.squareSizeLabel,
                tightSegments: ZodiannLayout.of(context) == ZodiannLayout.phone,
              ),
            ],
          ),
        );
        // The field fills its width, so a fixed input needs a fixed box. The
        // box is only 92 wide while there is no message; with one it takes
        // the row (the Wrap puts it on its own line), so the message is not
        // squeezed into the input's width (the input stays 92).
        final cellsField = grouped(
          SizedBox(
            width: _failed && constraints.hasBoundedWidth
                ? constraints.maxWidth
                : _cellsWidth,
            child: ZodiannTextField(
              label: l10n.squareCellsLabel,
              controller: _controller,
              focusNode: _focus,
              enabled: custom,
              ltr: true,
              inputWidth: _cellsWidth,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _commit(),
              errorText: _failed
                  ? l10n.squareCellsError(
                      minCustomCells,
                      maxCustomCells,
                      squareSideForCells(maxCustomCells),
                    )
                  : null,
            ),
          ),
        );
        return widget.arrange?.call(sizeControl, cellsField) ??
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: ZodiannSpace.s4,
              runSpacing: ZodiannSpace.s2,
              children: [sizeControl, cellsField],
            );
      },
    );
  }
}
