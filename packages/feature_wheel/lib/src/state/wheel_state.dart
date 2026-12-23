import 'dart:async';

import 'package:astro_core/astro_core.dart'
    show
        SupportedDateRange,
        SupportedRangeSide,
        normalizeDegrees,
        signedDegreesBetween;
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../crossings/crossing_filter.dart';
import '../time/wheel_clock.dart';
import '../time/wheel_positions.dart'
    show sunLongitudeAt, wheelEphemerisProvider;

/// What a drag on the wheel does (WH-9, ZOD-WHL-010).
enum WheelDragMode {
  /// Only the display rotates; time stays fixed.
  rotateWheel,

  /// A counter-clockwise drag advances time, one degree per day
  /// (ZOD-WHL-011).
  changeDate,
}

/// How far one back, forward or playback step moves the moment (WH-11,
/// ZOD-WHL-015).
///
/// The lengths are fixed durations: across a daylight-saving change the clock
/// time shown moves by one hour (NFR-A3).
enum WheelStep {
  /// One hour.
  hour(Duration(hours: 1)),

  /// 24 hours.
  day(Duration(hours: 24)),

  /// 168 hours.
  week(Duration(hours: 168)),

  /// 720 hours.
  thirtyDays(Duration(hours: 720));

  const WheelStep(this.length);

  /// The absolute time one step covers.
  final Duration length;
}

/// What the wheel is restored to on relaunch (ZOD-DAT-007): the last-viewed
/// moment, the drag mode and the step. The pointer is not part of it: it is
/// the Sun at [moment] (WH-14), and `playing` is never restored.
@immutable
final class WheelRestore {
  /// A restore to [moment] (UTC), [dragMode] and [step].
  WheelRestore({
    required this.moment,
    required this.dragMode,
    required this.step,
  }) : assert(moment.isUtc, 'the moment must be UTC');

  /// The moment to show, a UTC instant.
  final DateTime moment;

  /// The drag mode to start in.
  final WheelDragMode dragMode;

  /// The step size to start with.
  final WheelStep step;
}

/// Where the app hands the wheel what to restore (ZOD-DAT-007): a function,
/// asked on every build of the screen's state, that returns the restored
/// state or null for a fresh one. The app binds it to a one-shot source, so a
/// rebuild after "Delete all data" or an import starts fresh.
///
/// A read-only injection seam holding no screen state (ARCH-3); feature code
/// never touches storage.
final Provider<WheelRestoreSource> wheelRestoreProvider =
    Provider<WheelRestoreSource>(
      (ref) =>
          () => null,
    );

/// What [wheelRestoreProvider] holds: the restore to apply, or null.
typedef WheelRestoreSource = WheelRestore? Function();

/// The zodiac wheel screen's state (ZOD-WHL-001).
///
/// The longitude under the fixed pointer, the drag mode, the displayed moment
/// (ZOD-WHL-014), the step size (ZOD-WHL-015), whether it is playing
/// (ZOD-WHL-017) and the degree-crossings filter (ZOD-WHL-020). It stays the screen's one state provider (ARCH-3);
/// everything derived from it is a pure function of it and of the injected
/// providers.
@immutable
final class WheelState {
  /// A state with the pointer at [pointerLongitude] degrees, at [moment].
  /// Without a [crossingFilter] it has the default one for [moment] in UTC;
  /// the controller passes the one for the device's zone.
  WheelState({
    this.pointerLongitude = 0,
    this.dragMode = WheelDragMode.rotateWheel,
    required this.moment,
    this.step = WheelStep.day,
    this.playing = false,
    CrossingFilter? crossingFilter,
    this.momentResets = 0,
  })
    // Debug asserts: release relies on the controller normalising.
    : assert(pointerLongitude >= 0 && pointerLongitude < 360),
       assert(moment.isUtc, 'the moment must be UTC'),
       crossingFilter =
           crossingFilter ??
           defaultCrossingFilter(moment, FixedOffsetTimeZone(0));

  /// The ecliptic longitude under the fixed pointer, in `[0, 360)`. A drag
  /// sets it, and so does a snap (ZOD-WHL-019), frame by frame.
  final double pointerLongitude;

  /// What a drag on the wheel does.
  final WheelDragMode dragMode;

  /// The moment the wheel shows, a UTC instant.
  final DateTime moment;

  /// The selected step size.
  final WheelStep step;

  /// Whether time is advancing by itself (ZOD-WHL-017).
  final bool playing;

  /// What the degree-crossings fields hold (ZOD-WHL-020), always a valid range
  /// when it was set.
  final CrossingFilter crossingFilter;

  /// How many times a moment was chosen that replaces whatever the date field
  /// holds ([WheelController.goToMoment]).
  final int momentResets;

  /// Whether moving [units] steps from [moment] (backward when negative) lands
  /// inside the supported date range (ZOD-WHL-016). Only the target counts.
  bool canStepBy(int units) =>
      SupportedDateRange.classify(moment.add(step.length * units)) ==
      SupportedRangeSide.inside;

  /// This state with the given fields replaced.
  WheelState copyWith({
    double? pointerLongitude,
    WheelDragMode? dragMode,
    DateTime? moment,
    WheelStep? step,
    bool? playing,
    CrossingFilter? crossingFilter,
    int? momentResets,
  }) => WheelState(
    pointerLongitude: pointerLongitude ?? this.pointerLongitude,
    dragMode: dragMode ?? this.dragMode,
    moment: moment ?? this.moment,
    step: step ?? this.step,
    playing: playing ?? this.playing,
    crossingFilter: crossingFilter ?? this.crossingFilter,
    momentResets: momentResets ?? this.momentResets,
  );

  @override
  bool operator ==(Object other) =>
      other is WheelState &&
      other.pointerLongitude == pointerLongitude &&
      other.dragMode == dragMode &&
      other.moment == moment &&
      other.step == step &&
      other.playing == playing &&
      other.crossingFilter == crossingFilter &&
      other.momentResets == momentResets;

  @override
  int get hashCode => Object.hash(
    pointerLongitude,
    dragMode,
    moment,
    step,
    playing,
    crossingFilter,
    momentResets,
  );
}

/// Holds the [WheelState] and changes it.
class WheelController extends Notifier<WheelState> {
  /// The time between two playback steps (WH-11, MASTER §12).
  static const Duration playbackInterval = Duration(milliseconds: 110);

  /// How long a snap takes (WH-13, MASTER §12).
  static const Duration snapDuration = Duration(milliseconds: 450);

  /// Runs only while [WheelState.playing].
  Timer? _timer;

  /// Runs only while a snap turns the wheel.
  Ticker? _snap;

  @override
  WheelState build() {
    ref.onDispose(() {
      _timer?.cancel();
      cancelSnap();
    });
    final restore = ref.read(wheelRestoreProvider)();
    final now = restore?.moment ?? ref.read(wheelClockProvider)().toUtc();
    // The wheel opens with the Sun under the pointer (WH-14, ZOD-WHL-023), in
    // place on the first frame: no snap. A Sun without a position leaves 0.
    final sun = sunLongitudeAt(ref.read(wheelEphemerisProvider), now);
    return WheelState(
      moment: now,
      dragMode: restore?.dragMode ?? WheelDragMode.rotateWheel,
      step: restore?.step ?? WheelStep.day,
      pointerLongitude: sun == null ? 0 : normalizeDegrees(sun),
      crossingFilter: defaultCrossingFilter(
        now,
        ref.read(wheelTimeZoneProvider),
      ),
    );
  }

  /// Steps forward by the selected step every [playbackInterval], the first
  /// time one interval from now, until [pause] or the end of the supported
  /// range. Other changes to the state do not stop it or restart its timer.
  ///
  /// Does nothing when already playing, or when no step fits.
  void play() {
    if (state.playing || !state.canStepBy(1)) return;
    _timer = Timer.periodic(playbackInterval, (_) => _tick());
    _show(state.copyWith(playing: true));
  }

  /// Stops playback; the moment stays.
  void pause() {
    _timer?.cancel();
    _timer = null;
    _show(state.copyWith(playing: false));
  }

  /// One step, then stops at once if the next one would not fit.
  void _tick() {
    stepBy(1);
    if (!state.canStepBy(1)) pause();
  }

  /// Puts [longitude] under the pointer, normalised into `[0, 360)`, and
  /// cancels a running snap.
  ///
  /// Throws [ArgumentError] for NaN or infinity (the state stays unchanged,
  /// and a running snap goes on).
  void setPointerLongitude(double longitude) {
    final target = normalizeDegrees(longitude);
    cancelSnap();
    _show(state.copyWith(pointerLongitude: target));
  }

  /// Turns the wheel until [longitude] is under the pointer, by the shortest
  /// arc (ZOD-WHL-019, WH-13): over [snapDuration] with `easeInOutCubic`, or in
  /// one change when [animate] is false (the system asks for reduced motion).
  /// At exactly 180° the longitude decreases. It replaces a running snap,
  /// starting from where the wheel is. Playback is left as it is.
  ///
  /// Throws [ArgumentError] for NaN or infinity, changing nothing.
  void snapTo(double longitude, {required bool animate}) {
    final target = normalizeDegrees(longitude);
    cancelSnap();
    final from = state.pointerLongitude;
    final arc = signedDegreesBetween(from, target);
    if (!animate || arc == 0) {
      _show(state.copyWith(pointerLongitude: target));
      return;
    }
    _snap = Ticker((elapsed) {
      final t = elapsed.inMicroseconds / snapDuration.inMicroseconds;
      final done = t >= 1;
      if (done) cancelSnap();
      _show(
        state.copyWith(
          pointerLongitude: done
              ? target
              : normalizeDegrees(
                  from + arc * Curves.easeInOutCubic.transform(t),
                ),
        ),
      );
    })..start();
  }

  /// Stops a running snap; the wheel stays where it is.
  void cancelSnap() {
    _snap?.dispose();
    _snap = null;
  }

  /// Chooses what a drag does; the pointer stays where it is.
  void setDragMode(WheelDragMode mode) => _show(state.copyWith(dragMode: mode));

  /// Shows [utc]; everything else stays.
  ///
  /// Throws [ArgumentError] if [utc] is not UTC (the state stays unchanged).
  void setMoment(DateTime utc) {
    if (!utc.isUtc) throw ArgumentError.value(utc, 'utc', 'must be UTC');
    _show(state.copyWith(moment: utc));
  }

  /// Shows [utc] and counts a reset, so the date field drops whatever it holds
  /// (ZOD-WHL-022): typed or rejected text cannot stand against a chosen time.
  ///
  /// Throws [ArgumentError] if [utc] is not UTC (the state stays unchanged).
  void goToMoment(DateTime utc) {
    if (!utc.isUtc) throw ArgumentError.value(utc, 'utc', 'must be UTC');
    _show(state.copyWith(moment: utc, momentResets: state.momentResets + 1));
  }

  /// Shows the current instant, read from [wheelClockProvider].
  void setNow() => setMoment(ref.read(wheelClockProvider)().toUtc());

  /// Chooses the step size; the moment stays.
  void setStep(WheelStep step) => _show(state.copyWith(step: step));

  /// Moves the moment by [units] of the selected step, backward when
  /// negative.
  ///
  /// Does nothing when the target would leave the supported date range
  /// ([WheelState.canStepBy]): a step is never shortened. [setMoment] itself
  /// applies no limit.
  void stepBy(int units) {
    if (!state.canStepBy(units)) return;
    setMoment(state.moment.add(state.step.length * units));
  }

  /// Turns the wheel [degrees] whole degrees counter-clockwise, clockwise when
  /// negative (ZOD-WHL-012, WH-10), as the selected drag mode says.
  ///
  /// Rotate mode lowers the pointer longitude by [degrees] (it wraps, and a
  /// running snap is cancelled). Change-date mode moves the moment [degrees]
  /// days forward (WH-9: counter-clockwise advances), clamped to the supported
  /// range rather than ignored at the edge, and pauses playback so the next
  /// tick cannot overwrite it; the date field is told to drop typed text, as
  /// at the start of a drag. Zero does nothing, not even pause.
  void turnBy(int degrees) {
    if (degrees == 0) return;
    if (state.dragMode == WheelDragMode.rotateWheel) {
      setPointerLongitude(state.pointerLongitude - degrees);
      return;
    }
    cancelSnap();
    pause();
    final target = state.moment.add(Duration(days: degrees));
    goToMoment(
      target.isBefore(SupportedDateRange.start)
          ? SupportedDateRange.start
          : target.isAfter(SupportedDateRange.end)
          ? SupportedDateRange.end
          : target,
    );
  }

  /// Sets the degree-crossings filter; everything else stays.
  ///
  /// Throws [ArgumentError] (the state stays unchanged) when new dates are not
  /// accepted by [checkCrossingDates]. Unchanged dates are not checked again,
  /// so another field can still change after the device's zone has.
  void setCrossingFilter(CrossingFilter filter) {
    final held = state.crossingFilter;
    if (filter.from != held.from || filter.to != held.to) {
      final problem = checkCrossingDates(
        filter.from,
        filter.to,
        ref.read(wheelTimeZoneProvider),
      );
      if (problem != null) {
        throw ArgumentError.value(filter, 'filter', problem.name);
      }
    }
    _show(state.copyWith(crossingFilter: filter));
  }

  void _show(WheelState next) {
    if (next != state) state = next;
  }
}

/// The wheel screen's one provider; every derived value is a pure function of
/// its state (ARCH-3).
final NotifierProvider<WheelController, WheelState> wheelStateProvider =
    NotifierProvider<WheelController, WheelState>(WheelController.new);
