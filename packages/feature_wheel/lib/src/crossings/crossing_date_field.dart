import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show showDatePicker;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannIcons, ZodiannLocalizations, ZodiannTextField;

import '../time/wheel_clock.dart';
import '../time/wheel_time_format.dart';
import 'crossing_filter.dart';

/// One date of the degree-crossings filter (ZOD-WHL-020): typed text, or the
/// calendar icon's picker.
///
/// It checks nothing but the format. [onCommitted] gets the parsed date, or
/// null for other text, on Enter, on leaving the field and from the picker,
/// never per keystroke. The text is rewritten only when [value] or the
/// language changes, so text that was not accepted stays to be corrected.
class CrossingDateField extends ConsumerStatefulWidget {
  /// A date field showing [value], a UTC midnight.
  const CrossingDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onCommitted,
    this.errorText,
  });

  /// The label above the field.
  final String label;

  /// The date shown.
  final DateTime value;

  /// The typed or picked date, or null when the text is not a date.
  final ValueChanged<DateTime?> onCommitted;

  /// What is wrong, shown under the field, or null.
  final String? errorText;

  @override
  ConsumerState<CrossingDateField> createState() => _CrossingDateFieldState();
}

class _CrossingDateFieldState extends ConsumerState<CrossingDateField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool? _hebrew;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    if (hebrew == _hebrew) return;
    _hebrew = hebrew;
    _rewrite();
  }

  @override
  void didUpdateWidget(CrossingDateField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _rewrite();
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _rewrite() =>
      _controller.text = formatWallDate(widget.value, hebrew: _hebrew!);

  void _onFocus() {
    if (!_focus.hasFocus) _commit();
  }

  void _commit() =>
      widget.onCommitted(parseWallDate(_controller.text, hebrew: _hebrew!));

  Future<void> _pick() async {
    final bounds = crossingDateBounds(ref.read(wheelTimeZoneProvider));
    var initial = widget.value;
    if (initial.isBefore(bounds.first)) initial = bounds.first;
    if (initial.isAfter(bounds.last)) initial = bounds.last;
    // The picker works in local DateTimes; only the calendar date matters.
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final date = await showDatePicker(
      context: context,
      initialDate: local(initial),
      firstDate: local(bounds.first),
      lastDate: local(bounds.last),
    );
    if (date == null || !mounted) return;
    _controller.text = formatWallDate(date, hebrew: _hebrew!);
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    // A touch tap elsewhere leaves the field, which applies the typed value
    // (Flutter does not unfocus on a touch tap outside on Android or iOS).
    return TapRegion(
      onTapOutside: (_) => _focus.unfocus(),
      child: ZodiannTextField(
        label: widget.label,
        controller: _controller,
        focusNode: _focus,
        leadingIcon: ZodiannIcons.calendar,
        onLeadingIconTap: _pick,
        leadingIconSemanticLabel: ZodiannLocalizations.of(context)
            .wheelTimeOpenPicker,
        ltr: true,
        errorText: widget.errorText,
        keyboardType: TextInputType.datetime,
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}
