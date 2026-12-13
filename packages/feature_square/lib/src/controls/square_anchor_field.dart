import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart'
    show TimeOfDay, showDatePicker, showTimePicker;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannBreakpoint,
        ZodiannButton,
        ZodiannButtonVariant,
        ZodiannIcon,
        ZodiannIcons,
        ZodiannLocalizations,
        ZodiannSize,
        ZodiannSpace,
        ZodiannTextField;

import '../state/square_anchor.dart';
import '../state/square_anchor_text.dart';
import '../state/square_clock.dart';
import '../state/square_state.dart';

/// The Square screen's anchor field and its "Anchor to today" / "Anchor to
/// now" button (SQ-5, ZOD-SQR-002). Numbers mode has no anchor, so nothing is
/// shown there (DESIGN_DECISIONS D15).
///
/// The field is typed text, checked when the user presses Enter or leaves it,
/// never per keystroke, or chosen from the icon's date (and time) pickers. A valid
/// value goes to `SquareController.setAnchor` at once. An invalid one shows how
/// to fix it under the field (NFR-R2), keeps the typed text, and leaves the
/// last valid anchor. A change made elsewhere updates the text unless the user
/// is mid-edit.
///
/// Dates mode shows and reads the anchor's own calendar date; a typed date is
/// that day at 00:00. Date-and-time mode shows the anchor instant in the
/// device zone, so it matches the centre cell after travel, and reads typed
/// text as device wall-clock time (a skipped time is an error).
class SquareAnchorField extends ConsumerStatefulWidget {
  /// The field and its shortcut button.
  const SquareAnchorField({super.key});

  @override
  ConsumerState<SquareAnchorField> createState() => _SquareAnchorFieldState();
}

class _SquareAnchorFieldState extends ConsumerState<SquareAnchorField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// Keeps the text field mounted, and focused, when the layout switches
  /// between a row and a column at large text.
  final GlobalKey _fieldKey = GlobalKey();

  /// The text the state's anchor gives; the field is mid-edit when it differs.
  String _canonical = '';

  /// What is wrong with the typed text, or null.
  ParsedAnchor? _failure;

  bool get _hebrew => Localizations.localeOf(context).languageCode == 'he';

  SquareMode get _mode => ref.read(squareStateProvider).mode;

  String _format() {
    final state = ref.read(squareStateProvider);
    final wall = anchorShownWallClock(
      state.anchor,
      state.mode,
      ref.read(squareTimeZoneProvider),
    );
    return state.mode == SquareMode.datetime
        ? formatAnchorDateTime(wall, hebrew: _hebrew)
        : formatAnchorDate(wall, hebrew: _hebrew);
  }

  /// The device's time zone may have changed while the app was away.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _syncText, onResume: _syncText);
    _focus.addListener(_onFocus);
    ref.listenManual(
      squareStateProvider.select((s) => s.anchor),
      (_, _) => _syncText(),
    );
    // The text's format and the error's wording depend on the mode.
    ref.listenManual(
      squareStateProvider.select((s) => s.mode),
      (_, _) => _showAnchor(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The language may have changed (the zone is read when the text is made).
    _syncText();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Shows the state's anchor, unless the user has typed something else.
  void _syncText() {
    final next = _format();
    final editing = _controller.text != _canonical;
    _canonical = next;
    // Writing the same text would still drop the cursor and selection.
    if (!editing && _controller.text != next) _controller.text = next;
  }

  /// Shows the state's anchor over anything typed, and drops the error.
  void _showAnchor() {
    _canonical = _format();
    _controller.text = _canonical;
    if (mounted && _failure != null) setState(() => _failure = null);
  }

  void _onFocus() {
    if (_focus.hasFocus) return;
    _commit();
    _syncText();
  }

  /// Applies the typed text if it is a valid, different value.
  void _commit() {
    if (_controller.text == _canonical) {
      if (_failure != null) setState(() => _failure = null);
      return;
    }
    final zone = ref.read(squareTimeZoneProvider);
    final result = _mode == SquareMode.datetime
        ? parseAnchorDateTime(_controller.text, zone, hebrew: _hebrew)
        : parseAnchorDate(_controller.text, zone, hebrew: _hebrew);
    if (result is AnchorParsed) {
      ref.read(squareStateProvider.notifier).setAnchor(result.anchor);
      _showAnchor();
    } else {
      setState(() => _failure = result);
    }
  }

  void _anchorToCurrent() {
    ref.read(squareStateProvider.notifier).anchorToCurrent();
    _showAnchor();
  }

  Future<void> _pick() async {
    final state = ref.read(squareStateProvider);
    final wall = anchorShownWallClock(
      state.anchor,
      state.mode,
      ref.read(squareTimeZoneProvider),
    );
    // After travel the shown date can fall just outside the pickable years.
    final first = DateTime(1);
    final last = DateTime(9999, 12, 31);
    var initial = DateTime(wall.year, wall.month, wall.day);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (date == null || !mounted) return;
    final fields = DateTime.utc(date.year, date.month, date.day);
    if (state.mode != SquareMode.datetime) {
      _controller.text = formatAnchorDate(fields, hebrew: _hebrew);
      _commit();
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    // The same path as typed text: format the chosen fields, then read them.
    _controller.text = formatAnchorDateTime(
      DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
      hebrew: _hebrew,
    );
    _commit();
  }

  String _errorText(ZodiannLocalizations l10n) {
    final hebrew = _hebrew;
    return switch (_failure) {
      AnchorMalformed() when _mode == SquareMode.datetime =>
        l10n.squareAnchorErrorDateTime(
          formatAnchorDateTime(DateTime.utc(2026, 11, 9, 12), hebrew: hebrew),
        ),
      AnchorMalformed() => l10n.squareAnchorErrorDate(
        formatAnchorDate(DateTime.utc(2026, 11, 9), hebrew: hebrew),
      ),
      AnchorTimeSkipped() => l10n.squareAnchorErrorSkipped,
      _ => '',
    };
  }

  // Widths in dp: the kit's input widths (square.html `.anchor-group .input`:
  // 210, and 190 on a tablet), then what the field and the button need besides
  // their text, and the text at scale 1 ("09/11/2026"; "Anchor to today").
  static const double _inputDesktop = 210;
  static const double _inputTablet = 190;
  static const double _fieldChrome = 40;
  static const double _fieldDigits = 80;
  static const double _buttonChrome = 56;
  static const double _buttonLabel = 100;

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(squareStateProvider.select((s) => s.mode));
    if (mode == SquareMode.numbers) return const SizedBox.shrink();
    final l10n = ZodiannLocalizations.of(context);
    final breakpoint = ZodiannBreakpoint.forWidth(
      MediaQuery.sizeOf(context).width,
    );
    final inputWidth = switch (breakpoint) {
      ZodiannBreakpoint.desktop => _inputDesktop,
      ZodiannBreakpoint.tablet => _inputTablet,
      ZodiannBreakpoint.phone => null,
    };
    final dateTime = mode == SquareMode.datetime;
    // One tap region for the field and the button: a touch tap anywhere else
    // leaves the field (Flutter does not unfocus on a touch tap outside on
    // Android or iOS), which applies the typed value.
    return TapRegion(
      onTapOutside: (_) => _focus.unfocus(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final field = ZodiannTextField(
            label: l10n.squareAnchorLabel,
            controller: _controller,
            focusNode: _focus,
            leadingIcon: dateTime ? ZodiannIcons.clock : ZodiannIcons.calendar,
            onLeadingIconTap: _pick,
            leadingIconSemanticLabel: l10n.squareAnchorOpenPicker,
            ltr: true,
            inputWidth: inputWidth,
            errorText: _failure == null ? null : _errorText(l10n),
            keyboardType: TextInputType.datetime,
            onSubmitted: (_) => _commit(),
          );
          final button = ZodiannButton(
            label: dateTime ? l10n.squareAnchorNow : l10n.squareAnchorToday,
            variant: ZodiannButtonVariant.accentOutline,
            icon: const ZodiannIcon(ZodiannIcons.anchor),
            onPressed: _anchorToCurrent,
          );
          // The digits and the label grow with the system's text; the rest
          // does not. Too narrow for the field beside the button, and the
          // button goes under the field.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final fieldWidth = inputWidth ?? _fieldChrome + _fieldDigits * scale;
          final beside =
              !constraints.hasBoundedWidth ||
              constraints.maxWidth >=
                  fieldWidth +
                      ZodiannSpace.s2 +
                      _buttonChrome +
                      _buttonLabel * scale;
          if (!beside) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: ZodiannSpace.s2,
              children: [
                KeyedSubtree(key: _fieldKey, child: field),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: button,
                ),
              ],
            );
          }
          // The button sits in a touch slot; the field has none.
          final aligned = Padding(
            padding: const EdgeInsets.only(bottom: ZodiannSize.fieldSlotInset),
            child: KeyedSubtree(key: _fieldKey, child: field),
          );
          // With a message the whole takes the row it is in, so in a wrapping
          // row it gets a line of its own and its height moves no neighbour.
          return SizedBox(
            width: _failure != null && constraints.hasBoundedWidth
                ? constraints.maxWidth
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: ZodiannSpace.s2,
              children: [
                if (inputWidth == null && constraints.hasBoundedWidth)
                  Expanded(child: aligned)
                else
                  // The field fills its width, so a fixed input needs a fixed
                  // box.
                  SizedBox(width: inputWidth, child: aligned),
                button,
              ],
            ),
          );
        },
      ),
    );
  }
}
