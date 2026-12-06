import 'package:astro_core/astro_core.dart' show normalizeDegrees;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
/// The longitude under the fixed pointer and the drag mode today; ZOD-WHL-014
/// adds time. It stays the screen's one provider (ARCH-3).
@immutable
final class WheelState {
  /// A state with the pointer at [pointerLongitude] degrees.
  const WheelState({
    this.pointerLongitude = 0,
    this.dragMode = WheelDragMode.rotateWheel,
  })
    // A debug assert: release relies on `setPointerLongitude` normalising.
    : assert(pointerLongitude >= 0 && pointerLongitude < 360);

  /// The ecliptic longitude under the fixed pointer, in `[0, 360)`.
  final double pointerLongitude;

  /// What a drag on the wheel does.
  final WheelDragMode dragMode;

  @override
  bool operator ==(Object other) =>
      other is WheelState &&
      other.pointerLongitude == pointerLongitude &&
      other.dragMode == dragMode;

  @override
  int get hashCode => Object.hash(pointerLongitude, dragMode);
}

/// Holds the [WheelState] and changes it.
class WheelController extends Notifier<WheelState> {
  @override
  WheelState build() => const WheelState();

  /// Puts [longitude] under the pointer, normalised into `[0, 360)`.
  ///
  /// Throws [ArgumentError] for NaN or infinity (the state stays unchanged).
  void setPointerLongitude(double longitude) {
    final next = WheelState(
      pointerLongitude: normalizeDegrees(longitude),
      dragMode: state.dragMode,
    );
    if (next != state) state = next;
  }

  /// Chooses what a drag does; the pointer stays where it is.
  void setDragMode(WheelDragMode mode) {
    final next = WheelState(
      pointerLongitude: state.pointerLongitude,
      dragMode: mode,
    );
    if (next != state) state = next;
  }
}

/// The wheel screen's one provider; every derived value is a pure function of
/// its state (ARCH-3).
final NotifierProvider<WheelController, WheelState> wheelStateProvider =
    NotifierProvider<WheelController, WheelState>(WheelController.new);
