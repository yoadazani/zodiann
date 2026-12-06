import 'package:astro_core/astro_core.dart' show normalizeDegrees;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../time/wheel_clock.dart';

/// What a drag on the wheel does (WH-9, ZOD-WHL-010).
enum WheelDragMode {
  /// Only the display rotates; time stays fixed.
  rotateWheel,

  /// A counter-clockwise drag advances time, one degree per day
  /// (ZOD-WHL-011).
  changeDate,
}

/// The zodiac wheel screen's state (ZOD-WHL-001).
///
/// The longitude under the fixed pointer, the drag mode and the displayed
/// moment (ZOD-WHL-014). It stays the screen's one state provider (ARCH-3);
/// everything derived from it is a pure function of it and of the injected
/// providers.
@immutable
final class WheelState {
  /// A state with the pointer at [pointerLongitude] degrees, at [moment].
  WheelState({
    this.pointerLongitude = 0,
    this.dragMode = WheelDragMode.rotateWheel,
    required this.moment,
  })
    // Debug asserts: release relies on the controller normalising.
    : assert(pointerLongitude >= 0 && pointerLongitude < 360),
       assert(moment.isUtc, 'the moment must be UTC');

  /// The ecliptic longitude under the fixed pointer, in `[0, 360)`.
  final double pointerLongitude;

  /// What a drag on the wheel does.
  final WheelDragMode dragMode;

  /// The moment the wheel shows, a UTC instant.
  final DateTime moment;

  @override
  bool operator ==(Object other) =>
      other is WheelState &&
      other.pointerLongitude == pointerLongitude &&
      other.dragMode == dragMode &&
      other.moment == moment;

  @override
  int get hashCode => Object.hash(pointerLongitude, dragMode, moment);
}

/// Holds the [WheelState] and changes it.
class WheelController extends Notifier<WheelState> {
  @override
  WheelState build() =>
      WheelState(moment: ref.read(wheelClockProvider)().toUtc());

  /// Puts [longitude] under the pointer, normalised into `[0, 360)`.
  ///
  /// Throws [ArgumentError] for NaN or infinity (the state stays unchanged).
  void setPointerLongitude(double longitude) {
    final next = WheelState(
      pointerLongitude: normalizeDegrees(longitude),
      dragMode: state.dragMode,
      moment: state.moment,
    );
    if (next != state) state = next;
  }

  /// Chooses what a drag does; the pointer stays where it is.
  void setDragMode(WheelDragMode mode) {
    final next = WheelState(
      pointerLongitude: state.pointerLongitude,
      dragMode: mode,
      moment: state.moment,
    );
    if (next != state) state = next;
  }

  /// Shows [utc]; the pointer and the mode stay.
  ///
  /// Throws [ArgumentError] if [utc] is not UTC (the state stays unchanged).
  void setMoment(DateTime utc) {
    if (!utc.isUtc) throw ArgumentError.value(utc, 'utc', 'must be UTC');
    final next = WheelState(
      pointerLongitude: state.pointerLongitude,
      dragMode: state.dragMode,
      moment: utc,
    );
    if (next != state) state = next;
  }

  /// Shows the current instant, read from [wheelClockProvider].
  void setNow() => setMoment(ref.read(wheelClockProvider)().toUtc());
}

/// The wheel screen's one provider; every derived value is a pure function of
/// its state (ARCH-3).
final NotifierProvider<WheelController, WheelState> wheelStateProvider =
    NotifierProvider<WheelController, WheelState>(WheelController.new);
