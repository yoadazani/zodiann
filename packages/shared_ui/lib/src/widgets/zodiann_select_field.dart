import 'package:material_ui/material_ui.dart';

import '../icons/zodiann_icon.dart';
import '../icons/zodiann_icons.g.dart';
import '../theme/tokens/zodiann_dimensions.dart';
import '../theme/tokens/zodiann_states.dart';
import '../theme/zodiann_surfaces.dart';
import '../theme/zodiann_text_styles.dart';
import 'zodiann_text_field.dart' show ZodiannFieldHaloPainter;

/// One choice of a [ZodiannSelectField].
final class ZodiannSelectOption<T> {
  /// An option selecting [value], shown as [label].
  const ZodiannSelectOption({required this.value, required this.label});

  /// What [ZodiannSelectField.onChanged] receives. May be null when `T` is
  /// nullable ("Any sign").
  final T value;

  /// The visible name, localized by the caller.
  final String label;
}

/// A field that opens a menu of choices (MASTER.md §10; kit.css `.field` and
/// `.input.select`, ZOD-WHL-020): a label above a 40 px box holding the current
/// value and a down chevron.
///
/// The label, the gap and the box are one target that opens the menu. The menu
/// is Material's, in app colours, since no design shows it open: `surface-2`
/// with a `line` outline and no shadow, as wide as the field, at most
/// [ZodiannSize.selectMenuMaxHeight] high and scrolling, with 44 px items. The
/// selected item has the `accent-soft` fill and a 3 px `accent` bar on its
/// start edge, so it is never marked by colour alone.
///
/// Keyboard: Enter or Space opens the menu on the selected item, arrows move,
/// Escape closes. The widget keeps no selection: the parent passes [value] and
/// updates it from [onChanged], which is not called for the current value.
/// [onChanged] null disables the field (45 %).
///
/// [ltr] is for numbers (L-7): the value and the items are laid out left to
/// right and start at the physical left, also in a Hebrew layout.
class ZodiannSelectField<T> extends StatefulWidget {
  /// A select field with its visible, localized [label].
  ZodiannSelectField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.ltr = false,
  }) : assert(options.isNotEmpty, 'a select field needs at least one option'),
       assert(
         options.map((o) => o.value).toSet().length == options.length,
         'option values must be unique',
       ),
       assert(
         options.any((o) => o.value == value),
         'value must be one of the options',
       );

  /// The label above the field.
  final String label;

  /// The choices, in menu order.
  final List<ZodiannSelectOption<T>> options;

  /// The selected choice.
  final T value;

  /// Called with a newly chosen value; null disables the field.
  final ValueChanged<T>? onChanged;

  /// Lay the value and the items out left to right (L-7).
  final bool ltr;

  /// Identifies the drawn 40 px box in tests.
  @visibleForTesting
  static const Key boxKey = ValueKey<String>('zodiann-select-field-box');

  /// Identifies the selected item's start bar in tests.
  @visibleForTesting
  static const Key selectedBarKey = ValueKey<String>(
    'zodiann-select-field-bar',
  );

  @override
  State<ZodiannSelectField<T>> createState() => _ZodiannSelectFieldState<T>();
}

class _ZodiannSelectFieldState<T> extends State<ZodiannSelectField<T>> {
  final MenuController _menu = MenuController();
  final FocusNode _focus = FocusNode();

  /// On the selected item, which takes focus when the menu opens.
  final FocusNode _selected = FocusNode();

  bool _highlight = false;

  @override
  void dispose() {
    _focus.dispose();
    _selected.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_menu.isOpen) {
      _menu.close();
      return;
    }
    _focus.requestFocus();
    _menu.open();
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
  }

  void _revealSelected() {
    final item = _selected.context;
    if (!mounted || item == null) return;
    _selected.requestFocus();
    // The menu's own scroll view only: scrolling a page behind it would close
    // the menu.
    final target = item.findRenderObject();
    if (target != null) {
      Scrollable.maybeOf(item)?.position.ensureVisible(target, alignment: 0.5);
    }
  }

  Widget _value(String text, TextStyle style) {
    final value = Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: widget.ltr ? TextDirection.ltr : null,
        style: style,
      ),
    );
    // L-7: a number starts at the physical left, so its start edge is the left.
    return widget.ltr
        ? Directionality(textDirection: TextDirection.ltr, child: value)
        : value;
  }

  Widget _item(
    ZodiannSelectOption<T> option,
    double width,
    ZodiannSurfaces s,
    ZodiannTextStyles t,
  ) {
    final selected = option.value == widget.value;
    final button = MenuItemButton(
      focusNode: selected ? _selected : null,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: const WidgetStatePropertyAll(
          Size(0, ZodiannSize.minTouchTarget),
        ),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: WidgetStatePropertyAll(s.text),
        backgroundColor: selected ? WidgetStatePropertyAll(s.accentSoft) : null,
      ),
      onPressed: () {
        if (!selected) widget.onChanged!(option.value);
      },
      child: SizedBox(
        width: width,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: ZodiannSize.minTouchTarget,
          ),
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              if (selected)
                PositionedDirectional(
                  key: ZodiannSelectField.selectedBarKey,
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: ZodiannSize.tableSelectedBar,
                  child: ColoredBox(color: s.accent),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZodiannSpace.s3,
                ),
                child: _value(option.label, t.body.copyWith(color: s.text)),
              ),
            ],
          ),
        ),
      ),
    );
    // "Not selected" is passed as nothing: false is a state of its own.
    return MergeSemantics(
      child: Semantics(selected: selected ? true : null, child: button),
    );
  }

  Widget _closed(ZodiannSurfaces s, ZodiannTextStyles t, bool enabled) {
    final focused = enabled && (_highlight || _menu.isOpen);
    final current = widget.options.firstWhere((o) => o.value == widget.value);
    Widget box = DecoratedBox(
      key: ZodiannSelectField.boxKey,
      decoration: BoxDecoration(
        color: s.bgRaised,
        borderRadius: ZodiannRadius.control,
        border: Border.all(
          color: focused ? s.accent : s.line,
          width: ZodiannSize.hairline,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ZodiannSize.control),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZodiannSpace.s3),
            child: Row(
              children: [
                Expanded(
                  child: _value(current.label, t.body.copyWith(color: s.text)),
                ),
                const SizedBox(width: ZodiannSpace.s2),
                ZodiannIcon(
                  ZodiannIcons.chevD,
                  size: ZodiannSize.iconSmall,
                  color: s.text3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (focused) {
      box = CustomPaint(
        painter: ZodiannFieldHaloPainter(
          color: s.accentSoft,
          width: ZodiannSize.fieldHalo,
          radius: ZodiannRadius.control.topLeft.x,
        ),
        child: box,
      );
    }
    if (!enabled) {
      box = Opacity(opacity: ZodiannStates.fieldDisabledOpacity, child: box);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: ZodiannSize.fieldGap),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(widget.label, style: t.label.copyWith(color: s.text2)),
          ),
        ),
        box,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final t = theme.extension<ZodiannTextStyles>()!;
    final enabled = widget.onChanged != null;
    final current = widget.options.firstWhere((o) => o.value == widget.value);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return MenuAnchor(
          controller: _menu,
          childFocusNode: _focus,
          onOpen: () => setState(() {}),
          onClose: () {
            if (mounted) setState(() {});
          },
          style: MenuStyle(
            backgroundColor: WidgetStatePropertyAll(s.surface2),
            elevation: const WidgetStatePropertyAll(0),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            side: WidgetStatePropertyAll(
              BorderSide(color: s.line, width: ZodiannSize.hairline),
            ),
            shape: const WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: ZodiannRadius.control),
            ),
            minimumSize: WidgetStatePropertyAll(Size(width, 0)),
            maximumSize: WidgetStatePropertyAll(
              Size(width, ZodiannSize.selectMenuMaxHeight),
            ),
          ),
          menuChildren: enabled
              ? [for (final o in widget.options) _item(o, width, s, t)]
              : const [],
          builder: (context, controller, _) => Semantics(
            container: true,
            button: true,
            enabled: enabled,
            label: widget.label,
            value: current.label,
            onTap: enabled ? _toggle : null,
            excludeSemantics: true,
            child: FocusableActionDetector(
              focusNode: _focus,
              enabled: enabled,
              mouseCursor: enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onShowFocusHighlight: (v) => setState(() => _highlight = v),
              actions: {
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) => _toggle(),
                ),
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? _toggle : null,
                child: _closed(s, t, enabled),
              ),
            ),
          ),
        );
      },
    );
  }
}
