import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannLocalizations, ZodiannSurfaces, ZodiannTextStyles;

import '../state/wheel_state.dart';
import 'wheel_clock.dart';
import 'wheel_time_format.dart';

/// "Device time, Asia/Jerusalem (UTC+2)": the device's zone at the end of the
/// Time panel's transport row (ZOD-WHL-014, MASTER §7.3; kit `.hint.tz`).
///
/// The name is the device's, from [deviceZoneNameProvider] (null: the offset
/// alone), and the offset is the one in force at the shown moment, so it
/// follows daylight saving. Nothing here is a fixed value (criterion 3).
/// `WheelTransportRow` places it at the end of its row.
class WheelTimeZoneLabel extends ConsumerWidget {
  /// The zone label.
  const WheelTimeZoneLabel({super.key});

  // Left-to-right isolates around the Latin runs, so a zone name and an offset
  // keep their order inside Hebrew text (L-7).
  static String _ltr(String text) =>
      '${String.fromCharCode(0x2066)}$text${String.fromCharCode(0x2069)}';

  // A word joiner (U+2060) after each slash: the line may break before or after
  // the zone name, never inside "Asia/Jerusalem", which the longer Hebrew label
  // otherwise split at the slash.
  static String _unbreakable(String name) =>
      name.replaceAll('/', '/${String.fromCharCode(0x2060)}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = ref.watch(wheelStateProvider.select((s) => s.moment));
    final LocalTimeZone zone = ref.watch(wheelTimeZoneProvider);
    final name = ref.watch(deviceZoneNameProvider);
    final l10n = ZodiannLocalizations.of(context);
    final offset = _ltr(formatUtcOffset(zone.offsetMinutesAt(moment)));
    final text = name == null
        ? l10n.wheelTimeZoneDeviceNoName(offset)
        : l10n.wheelTimeZoneDevice(_ltr(_unbreakable(name)), offset);
    final theme = Theme.of(context);
    // Kit `.hint`: --fs-xs in text-2; the label role is 12 medium.
    final style = theme.extension<ZodiannTextStyles>()!.label.copyWith(
      fontWeight: FontWeight.w400,
      color: theme.extension<ZodiannSurfaces>()!.text2,
    );
    // Kit `.tz`: end-aligned when it wraps.
    return Text(text, style: style, textAlign: TextAlign.end);
  }
}
