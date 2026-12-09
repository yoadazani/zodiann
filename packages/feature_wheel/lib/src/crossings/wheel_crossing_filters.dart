import 'package:astro_core/astro_core.dart'
    show Body, CrossingQuery, CrossingQueryRejectionReason, ZodiacSign;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../state/wheel_state.dart';
import '../time/wheel_clock.dart';
import '../time/wheel_time_format.dart';
import 'crossing_date_field.dart';
import 'crossing_filter.dart';

/// The degree-crossings filter row (ZOD-WHL-020, WH-16, WH-20; kit
/// `.filters`): Body, From, To, Sign and Degree, with its own padding and
/// bottom rule. It needs a bounded width.
///
/// A menu choice goes to the state at once. The two dates go together: a typed
/// date is held here until the pair is accepted, and until then the state
/// keeps the last accepted range and the field says how to fix it (NFR-R2).
class WheelCrossingFilters extends ConsumerStatefulWidget {
  /// The filter row.
  const WheelCrossingFilters({super.key});

  @override
  ConsumerState<WheelCrossingFilters> createState() =>
      _WheelCrossingFiltersState();
}

class _WheelCrossingFiltersState extends ConsumerState<WheelCrossingFilters> {
  /// One per field, so typed text and focus survive the change of layout.
  final List<GlobalKey> _keys = List.generate(5, (_) => GlobalKey());

  /// Typed dates not yet in the state.
  DateTime? _from;
  DateTime? _to;

  /// Whether a field holds text that is not a date.
  bool _badFrom = false;
  bool _badTo = false;

  Locale? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    final changed = _locale != null && _locale != locale;
    _locale = locale;
    if (!changed) return;
    // The date fields rewrite their text in the new format, so no text is bad.
    _badFrom = false;
    _badTo = false;
    // The state cannot be changed while dependencies are being resolved.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(_apply);
    });
  }

  CrossingFilter get _filter => ref.read(wheelStateProvider).crossingFilter;

  void _set(CrossingFilter filter) =>
      ref.read(wheelStateProvider.notifier).setCrossingFilter(filter);

  /// Moves the typed dates into the state, if both texts are dates and the
  /// range is accepted.
  void _apply() {
    if (_badFrom || _badTo || (_from == null && _to == null)) return;
    final next = _filter.copyWith(from: _from, to: _to);
    final problem = checkCrossingDates(
      next.from,
      next.to,
      ref.read(wheelTimeZoneProvider),
    );
    if (problem != null) return;
    _set(next);
    _from = null;
    _to = null;
  }

  void _commitFrom(DateTime? date) => setState(() {
    _badFrom = date == null;
    _from = date ?? _from;
    _apply();
  });

  void _commitTo(DateTime? date) => setState(() {
    _badTo = date == null;
    _to = date ?? _to;
    _apply();
  });

  /// The messages under From and To (a range problem shows under To).
  (String?, String?) _errors(
    ZodiannLocalizations l10n,
    DateTime from,
    DateTime to,
  ) {
    final hebrew = _locale!.languageCode == 'he';
    String format(DateTime date) => formatWallDate(date, hebrew: hebrew);
    final zone = ref.read(wheelTimeZoneProvider);
    final bounds = crossingDateBounds(zone);
    bool outside(DateTime date) =>
        date.isBefore(bounds.first) || date.isAfter(bounds.last);
    String? own(bool bad, DateTime? pending) {
      if (bad) {
        return l10n.crossingsErrorDateFormat(format(DateTime.utc(2026, 11, 9)));
      }
      if (pending != null && outside(pending)) {
        return l10n.rangeOutsideSupported(
          format(bounds.first),
          format(bounds.last),
        );
      }
      return null;
    }

    final fromError = own(_badFrom, _from);
    var toError = own(_badTo, _to);
    final pending = _from != null || _to != null;
    if (toError == null && !_badFrom && pending) {
      toError = switch (checkCrossingDates(from, to, zone)) {
        CrossingQueryRejectionReason.endBeforeStart =>
          l10n.crossingsErrorEndBeforeStart(format(from)),
        CrossingQueryRejectionReason.rangeTooLong => l10n.crossingsErrorTooLong(
          CrossingQuery.maxSpan.inDays,
          format(latestCrossingTo(from)),
        ),
        // Said under the field that holds the unsupported date.
        CrossingQueryRejectionReason.outsideSupportedRange || null => null,
      };
    }
    return (fromError, toError);
  }

  @override
  Widget build(BuildContext context) {
    // Only the filter: playback changes the rest of the state continually.
    final filter = ref.watch(
      wheelStateProvider.select((s) => s.crossingFilter),
    );
    final l10n = ZodiannLocalizations.of(context);
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    final width = MediaQuery.sizeOf(context).width;
    final from = _from ?? filter.from;
    final to = _to ?? filter.to;
    final (fromError, toError) = _errors(l10n, from, to);

    final fields = <Widget>[
      ZodiannSelectField<Body?>(
        label: l10n.tableColumnBody,
        value: filter.body,
        options: [
          ZodiannSelectOption(
            value: null,
            label: l10n.crossingsFilterAllButMoon,
          ),
          for (final body in Body.values)
            ZodiannSelectOption(value: body, label: l10n.bodyName(body)),
        ],
        onChanged: (body) => _set(_filter.withBody(body)),
      ),
      CrossingDateField(
        label: l10n.crossingsFilterFrom,
        value: from,
        errorText: fromError,
        onCommitted: _commitFrom,
      ),
      CrossingDateField(
        label: l10n.crossingsFilterTo,
        value: to,
        errorText: toError,
        onCommitted: _commitTo,
      ),
      ZodiannSelectField<ZodiacSign?>(
        label: l10n.tableColumnSign,
        value: filter.sign,
        options: [
          ZodiannSelectOption(value: null, label: l10n.crossingsFilterAnySign),
          for (final sign in ZodiacSign.values)
            ZodiannSelectOption(value: sign, label: l10n.signName(sign)),
        ],
        onChanged: (sign) => _set(_filter.withSign(sign)),
      ),
      ZodiannSelectField<int>(
        label: l10n.crossingsFilterDegree,
        value: filter.degree,
        ltr: true,
        options: [
          for (var degree = 0; degree < 30; degree++)
            ZodiannSelectOption(value: degree, label: wholeDegree(degree)),
        ],
        onChanged: (degree) => _set(_filter.copyWith(degree: degree)),
      ),
    ];
    final keyed = [
      for (var i = 0; i < fields.length; i++)
        KeyedSubtree(key: _keys[i], child: fields[i]),
    ];

    final phone = ZodiannBreakpoint.forWidth(width) == ZodiannBreakpoint.phone;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: s.lineSoft, width: ZodiannSize.hairline),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: phone ? ZodiannSpace.s4 : ZodiannSpace.s5,
          vertical: phone ? ZodiannSpace.s3 : ZodiannSpace.s4,
        ),
        // The kit's compact range is `max-width: 1100px`, inclusive.
        child: width <= ZodiannBreakpoints.desktop
            ? LayoutBuilder(
                builder: (context, constraints) {
                  // Two fields across need room for a whole date: the digits
                  // grow with the system's text, the rest of the field does
                  // not. Too narrow, and every field gets the full width.
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final across =
                      (constraints.maxWidth - ZodiannSpace.s3) / 2 >=
                      _dateFieldChrome + _dateDigits * scale;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    spacing: ZodiannSpace.s3,
                    children: across
                        ? [
                            keyed[0],
                            _row([keyed[1], keyed[2]], const [1, 1]),
                            _row([keyed[3], keyed[4]], const [1, 1]),
                          ]
                        : keyed,
                  );
                },
              )
            : _row(keyed, const [
                ZodiannSize.crossingFiltersBodyFlex,
                ZodiannSize.crossingFiltersFlex,
                ZodiannSize.crossingFiltersFlex,
                ZodiannSize.crossingFiltersFlex,
                ZodiannSize.crossingFiltersDegreeFlex,
              ]),
      ),
    );
  }

  /// What a date field needs besides its digits (padding, icon, border), and
  /// the width of the digits at text scale 1, in dp.
  static const double _dateFieldChrome = 40;
  static const double _dateDigits = 80;

  /// Fields side by side, top-aligned so a message under one moves no other.
  Widget _row(List<Widget> fields, List<int> flex) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: ZodiannSpace.s3,
    children: [
      for (var i = 0; i < fields.length; i++)
        Expanded(flex: flex[i], child: fields[i]),
    ],
  );
}
