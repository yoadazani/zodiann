import 'package:astro_core/astro_core.dart' show SupportedDateRange;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show localWallClock;
import 'package:material_ui/material_ui.dart'
    show TimeOfDay, showDatePicker, showTimePicker;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannButton,
        DateFormatRule,
        ZodiannButtonVariant,
        ZodiannIcons,
        ZodiannLocalizations,
        ZodiannSpace,
        ZodiannTextField;

import '../state/wheel_state.dart';
import 'wheel_clock.dart';
import 'wheel_time_format.dart';

/// The Time panel's date-and-time field and **Now** button (ZOD-WHL-014,
/// WH-11): they set the moment the wheel shows.
///
/// The field is typed text, checked when the user presses Enter or leaves it,
/// never per keystroke, or chosen from the calendar icon's pickers. A valid
/// value goes to [WheelController.setMoment] at once. An invalid one shows
/// how to fix it under the field (NFR-R2), keeps the typed text, and leaves
/// the last valid moment (D8). A change made elsewhere updates the text unless
/// the user is mid-edit. While playing (ZOD-WHL-017) a focused field is left
/// as it is, cursor included, and catches up when it loses focus or playback
/// stops. The kit lays the button at the end of the field's row.
class WheelTimeField extends ConsumerStatefulWidget {
  /// The field and the Now button.
  const WheelTimeField({super.key});

  @override
  ConsumerState<WheelTimeField> createState() => _WheelTimeFieldState();
}

class _WheelTimeFieldState extends ConsumerState<WheelTimeField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// Keeps the text field mounted, and focused, when the layout switches
  /// between a row and a column at large text.
  final GlobalKey _fieldKey = GlobalKey();

  /// The text the state's moment gives; the field is mid-edit when it differs.
  String _canonical = '';

  /// What is wrong with the typed text, or null.
  ParsedMomentResult? _failure;

  /// The rule last seen; a different one discards typed text (ZOD-L10-010, D6).
  DateFormatRule? _rule;

  String _format(DateTime moment) =>
      formatWheelMoment(moment, ref.read(wheelTimeZoneProvider), rule: _rule!);

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    // `playing` too: on the last tick the moment changes while still playing,
    // so the stop itself has to bring a focused field up to date.
    ref.listenManual(
      wheelStateProvider.select((s) => (s.moment, s.playing)),
      (_, _) => _syncText(),
    );
    ref.listenManual(
      wheelStateProvider.select((s) => s.momentResets),
      (_, _) => _showMoment(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rule = DateFormatRule.of(context);
    final changed = _rule != null && _rule != rule;
    _rule = rule;
    // The language or the order changed: typed text was written under the old
    // rule, so it is dropped and the held moment shows in the new one, even in
    // a focused field while playing (D6). Other dependency changes (text scale,
    // the zone) keep what is typed.
    if (changed) {
      _showMoment();
    } else {
      _syncText();
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Shows the state's moment, unless the user has typed something else.
  ///
  /// Does nothing to a focused field while playing: neither the text nor
  /// [_canonical] moves, so untouched text is never taken for an edit.
  void _syncText() {
    if (_focus.hasFocus && ref.read(wheelStateProvider).playing) return;
    final next = _format(ref.read(wheelStateProvider).moment);
    final editing = _controller.text != _canonical;
    _canonical = next;
    if (!editing) _controller.text = next;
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
    final result = parseWheelMoment(
      _controller.text,
      ref.read(wheelTimeZoneProvider),
      rule: _rule!,
    );
    if (result is ParsedMoment) {
      ref.read(wheelStateProvider.notifier).setMoment(result.utc);
      _canonical = _format(result.utc);
      _controller.text = _canonical;
      setState(() => _failure = null);
    } else {
      setState(() => _failure = result);
    }
  }

  void _now() {
    ref.read(wheelStateProvider.notifier).setNow();
    _showMoment();
  }

  /// Shows the state's moment over anything typed, and drops the error.
  void _showMoment() {
    _canonical = _format(ref.read(wheelStateProvider).moment);
    _controller.text = _canonical;
    setState(() => _failure = null);
  }

  /// The local calendar date of [utc] in the zone. The supported range is
  /// judged on the UTC instant, so its local dates depend on the zone: in
  /// Israel it ends on 1 January 2101 and in New York it starts on 31 December
  /// 1899.
  DateTime _localDate(DateTime utc) {
    final w = localWallClock(utc, ref.read(wheelTimeZoneProvider));
    return DateTime(w.year, w.month, w.day);
  }

  Future<void> _pick() async {
    final zone = ref.read(wheelTimeZoneProvider);
    final wall = localWallClock(ref.read(wheelStateProvider).moment, zone);
    final first = _localDate(SupportedDateRange.start);
    final last = _localDate(SupportedDateRange.end);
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
    _controller.text = _rule!.formatDateTime(
      DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
    );
    _commit();
  }

  String _errorText(ZodiannLocalizations l10n) {
    final rule = _rule!;
    return switch (_failure) {
      MalformedMoment() => l10n.wheelTimeErrorFormat(
        rule.shown(rule.formatDateTime(DateTime.utc(2026, 11, 9, 12))),
      ),
      NonexistentLocalTime() => l10n.wheelTimeErrorSkipped,
      // The range's ends as the zone's wall clock, so the message agrees with
      // what was typed (the range is judged on the UTC instant).
      MomentOutsideSupportedRange() => wheelRangeMessage(
        l10n,
        ref.read(wheelTimeZoneProvider),
        rule: rule,
      ),
      _ => '',
    };
  }

  // Widths in dp: what the field and Now need besides their text, and the text
  // at scale 1 ("09/11/2026 12:00"; the label).
  static const double _fieldChrome = 40;
  static const double _fieldDigits = 125;
  static const double _nowChrome = 32;
  static const double _nowLabel = 32;

  @override
  Widget build(BuildContext context) {
    final l10n = ZodiannLocalizations.of(context);
    // One tap region for the field and Now: a touch tap anywhere else leaves
    // the field (Flutter does not unfocus on a touch tap outside on Android or
    // iOS), which applies the typed value. A tap on Now is inside the region.
    return TapRegion(
      onTapOutside: (_) => _focus.unfocus(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          ZodiannTextField field({Widget? trailing}) => ZodiannTextField(
            label: l10n.wheelTimeDateTime,
            controller: _controller,
            focusNode: _focus,
            leadingIcon: ZodiannIcons.calendar,
            onLeadingIconTap: _pick,
            leadingIconSemanticLabel: l10n.wheelTimeOpenPicker,
            ltr: true,
            errorText: _failure == null ? null : _errorText(l10n),
            keyboardType: TextInputType.datetime,
            onSubmitted: (_) => _commit(),
            trailing: trailing,
            errorUnderInputOnly: true,
          );
          final now = ZodiannButton(
            label: l10n.wheelTimeNow,
            variant: ZodiannButtonVariant.accentOutline,
            onPressed: _now,
          );
          // The digits and the label grow with the system's text; the rest
          // does not. Too narrow for a whole date beside Now, and Now goes
          // under the field, which then has the whole width.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final beside =
              constraints.maxWidth >=
              _fieldChrome +
                  _fieldDigits * scale +
                  ZodiannSpace.s3 +
                  _nowChrome +
                  _nowLabel * scale;
          if (!beside) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: ZodiannSpace.s3,
              children: [
                KeyedSubtree(key: _fieldKey, child: field()),
                Align(alignment: AlignmentDirectional.centerStart, child: now),
              ],
            );
          }
          // Now is the field's trailing control, so it stays level with the
          // input box and the error goes under the box alone; a Row aligned to the
          // end put Now level with the bottom of the error and lifted the box.
          // The extra start padding keeps the 12 px (--s3) gap of the kit.
          return KeyedSubtree(
            key: _fieldKey,
            child: field(
              trailing: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: ZodiannSpace.s3 - ZodiannSpace.s2,
                ),
                child: now,
              ),
            ),
          );
        },
      ),
    );
  }
}
