import 'dart:convert';

import 'package:astro_core/astro_core.dart'
    show SupportedDateRange, SupportedRangeSide;
import 'package:feature_square/feature_square.dart'
    show SquareState, maxSquareStepHours, minSquareStepHours;
import 'package:feature_wheel/feature_wheel.dart'
    show WheelDragMode, WheelRestore, WheelState, WheelStep;
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;
import 'package:shared_storage/shared_storage.dart';

import '../navigation/app_route.dart';

/// The saved form of the last screen and of each screen's last state
/// (ZOD-DAT-007; DATA-2, NAV-5).
///
/// **One owner for these three keys:** this file is the only reader and writer
/// of their format. ZOD-SET-007 (`UserSettings`) must not fold them in: they
/// are view state, not settings, and stay out of the backup (D2).
///
/// A record is used whole or not at all: unset, wrong-typed, unparsable, of an
/// unknown version, or with any invalid field, it decodes to null and the
/// screen starts as on a first launch.
const SettingsKey<String> lastScreenKey = SettingsKey<String>('lastScreen');

/// See [lastScreenKey]. A JSON object: `v`, `moment`, `dragMode`, `step`.
const SettingsKey<String> lastWheelStateKey = SettingsKey<String>(
  'lastWheelState',
);

/// See [lastScreenKey]. A JSON object: `v`, `mode`, `size`, `stepHours`,
/// `customSize`, `anchor` (ISO-8601 with its offset, DATA-4).
const SettingsKey<String> lastSquareStateKey = SettingsKey<String>(
  'lastSquareState',
);

/// The storage names of the three keys, for the backup (D2).
const Set<String> lastStateKeyNames = {
  'lastScreen',
  'lastWheelState',
  'lastSquareState',
};

const int _version = 1;

/// The screen saved under [name] (an [AppRoute.name]), or null for null or an
/// unknown name.
AppRoute? decodeRoute(String? name) {
  for (final route in AppRoute.values) {
    if (route.name == name) return route;
  }
  return null;
}

/// The saved form of [state]: its moment, drag mode and step. The pointer is
/// the Sun at the moment (WH-14) and `playing` is never restored.
String encodeWheel(WheelState state) => jsonEncode({
  'v': _version,
  'moment': state.moment.toUtc().toIso8601String(),
  'dragMode': state.dragMode.name,
  'step': state.step.name,
});

/// The wheel to restore for [text], or null when it is not a valid record.
WheelRestore? decodeWheel(String? text) {
  final json = _object(text);
  if (json == null) return null;
  try {
    final moment = OffsetDateTime.parse(json['moment']! as String).instant;
    if (SupportedDateRange.classify(moment) != SupportedRangeSide.inside) {
      return null;
    }
    final mode = _named(WheelDragMode.values, json['dragMode']);
    final step = _named(WheelStep.values, json['step']);
    if (mode == null || step == null) return null;
    return WheelRestore(moment: moment, dragMode: mode, step: step);
  } on Object {
    return null;
  }
}

/// The saved form of [state]: mode, size, step, Custom flag and anchor (with
/// its offset). The tapped cell is not saved.
String encodeSquare(SquareState state) => jsonEncode({
  'v': _version,
  'mode': state.mode.name,
  'size': state.size,
  'stepHours': state.stepHours,
  'customSize': state.customSize,
  'anchor': state.anchor.toIso8601String(),
});

/// The square state to restore for [text], or null when it is not a valid
/// record.
SquareState? decodeSquare(String? text) {
  final json = _object(text);
  if (json == null) return null;
  try {
    final mode = _named(SquareMode.values, json['mode']);
    final size = json['size'];
    final step = json['stepHours'];
    final custom = json['customSize'];
    if (mode == null || size is! int || step is! int || custom is! bool) {
      return null;
    }
    // An odd side from 3 to 61 (the presets are 9 to 21 and Custom is any
    // other odd side).
    if (size < 3 || size > 61 || size.isEven) return null;
    if (step < minSquareStepHours || step > maxSquareStepHours) return null;
    final anchor = OffsetDateTime.parse(json['anchor']! as String);
    // The anchor field's own years (1 to 9999, on the wall clock): a record
    // near the end of DateTime's range makes the board throw while painting,
    // on every launch while the square is the last screen.
    if (anchor.wallClock.year < 1 || anchor.wallClock.year > 9999) return null;
    return SquareState(
      anchor: anchor,
      mode: mode,
      size: size,
      stepHours: step,
      customSize: custom,
    );
  } on Object {
    return null;
  }
}

Map<String, Object?>? _object(String? text) {
  if (text == null || text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, Object?>) return null;
    return decoded['v'] == _version ? decoded : null;
  } on FormatException {
    return null;
  }
}

T? _named<T extends Enum>(List<T> values, Object? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
