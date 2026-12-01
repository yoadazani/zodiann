// ZOD-TST-006: the app's SwissEphemeris adapter over the vendored library
// compiled on the host (tool/calc_grid.c). Needs gcc on the PATH. The library
// is compiled once and reached through a process, so a first pass records the
// calls the adapter makes, one run of calc_grid answers them, and a second
// pass replays the answers to the adapter.
import 'dart:io';

import 'package:astro_core/astro_core.dart' show Body, EphemerisResult;
import 'package:ephemeris_swiss/ephemeris_swiss.dart'
    show
        SwissCalcResult,
        SwissCalculationSource,
        SwissEphemeris,
        julianDayUt,
        seflgSwieph;

import '../../tool/horizons/swiss_host.dart'
    show ProcessRunner, SwissHostTool, compileSwissHostTool;

/// One call the adapter makes: `swe_calc_ut` (kind `ut`) or `swe_calc` (`tt`).
typedef HostRequest = ({String kind, double julianDay, int body, int flags});

/// The adapter's results, and what it asked the library for each. [port] is the
/// replaying adapter: it answers only the recorded pairs (and the node, which
/// needs no library call).
typedef HostAdapterRun = ({
  SwissEphemeris port,
  Map<(Body, DateTime), EphemerisResult> results,
  Map<(Body, DateTime), HostRequest> requests,
});

/// Records the call and answers nothing.
final class _Recording implements SwissCalculationSource {
  HostRequest? request;

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) {
    // The Julian day the native binding passes to the library.
    request = (
      kind: 'ut',
      julianDay: julianDayUt(utc),
      body: body,
      flags: flags,
    );
    return null;
  }

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) {
    request = (kind: 'tt', julianDay: tjdTt, body: body, flags: flags);
    return null;
  }
}

/// Answers each call with the library's answer to the same request.
final class _Replay implements SwissCalculationSource {
  const _Replay(this._answers);

  final Map<HostRequest, SwissCalcResult> _answers;

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) =>
      _answers[(
        kind: 'ut',
        julianDay: julianDayUt(utc),
        body: body,
        flags: flags,
      )]!;

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) =>
      _answers[(kind: 'tt', julianDay: tjdTt, body: body, flags: flags)]!;
}

SwissCalcResult _parse(String line) {
  final bar = line.indexOf('|');
  final fields = line.substring(0, bar).split(' ');
  return SwissCalcResult(
    longitude: double.parse(fields[0]),
    speed: double.parse(fields[1]),
    returnFlags: int.parse(fields[2]),
    error: line.substring(bar + 1),
  );
}

/// calc_grid compiled once, from the source under [_packageRoot], answering any
/// number of runs.
final class HostSwissLibrary {
  /// Throws [StateError] if compiling fails.
  HostSwissLibrary(this._packageRoot, {ProcessRunner run = Process.runSync})
    : _tool = compileSwissHostTool(_packageRoot, 'calc_grid.c', run: run);

  final Uri _packageRoot;
  final SwissHostTool _tool;

  String get _packagedData => _packageRoot.resolve('assets/ephe').toFilePath();

  /// The adapter's position of each of [bodies] (physical bodies, not the node)
  /// at each of [instants], with the library reading [dataDirectory], by
  /// default the packaged files.
  ///
  /// Throws [StateError] if `SE_EPHE_PATH` is set (it overrides the library's
  /// data path), if a body needs no library call, or if the C tool fails.
  HostAdapterRun adapterPositions(
    List<DateTime> instants,
    Iterable<Body> bodies, {
    String? dataDirectory,
  }) {
    _refuseEphePathVariable();

    final recording = _Recording();
    final recorder = SwissEphemeris(source: recording);
    final requests = <(Body, DateTime), HostRequest>{};
    for (final utc in instants) {
      for (final body in bodies) {
        recording.request = null;
        recorder.position(body, utc);
        requests[(body, utc)] =
            recording.request ??
            (throw StateError('no library call for ${body.name} at $utc'));
      }
    }

    final lines = _answer(
      dataDirectory ?? _packagedData,
      requests.values.toList(),
    );
    final adapter = SwissEphemeris(
      source: _Replay(Map.fromIterables(requests.values, lines.map(_parse))),
    );
    return (
      port: adapter,
      results: {
        for (final (body, utc) in requests.keys)
          (body, utc): adapter.position(body, utc),
      },
      requests: requests,
    );
  }

  /// The library's `swe_calc` with the packaged files at each Julian day in TT,
  /// for each body number, in one run.
  ///
  /// Throws [StateError] unless the tool prints one line per request, if
  /// `SE_EPHE_PATH` is set, or if the C tool fails.
  List<SwissCalcResult> calcTt(
    List<({double julianDayTt, int body})> asks, {
    required int flags,
  }) {
    _refuseEphePathVariable();
    final lines = _answer(_packagedData, [
      for (final ask in asks)
        (kind: 'tt', julianDay: ask.julianDayTt, body: ask.body, flags: flags),
    ]);
    return [for (final line in lines) _parse(line)];
  }

  /// The library's delta T with the packaged files and `SEFLG_SWIEPH`, in
  /// seconds, one per instant of [instants] read as UT.
  ///
  /// Throws [StateError] unless the tool prints one line per instant, if
  /// `SE_EPHE_PATH` is set, or if the C tool fails.
  List<double> deltaTSeconds(List<DateTime> instants) {
    _refuseEphePathVariable();
    final lines = _answer(_packagedData, [
      for (final utc in instants)
        (kind: 'dt', julianDay: julianDayUt(utc), body: 0, flags: seflgSwieph),
    ]);
    return [for (final line in lines) _parse(line).longitude];
  }

  /// Removes the build folder.
  void delete() => _tool.delete();

  /// One run for all of [requests]: Dart's shortest double text reads back
  /// exactly.
  List<String> _answer(String dataDirectory, List<HostRequest> requests) {
    final lines = _tool.run([
      dataDirectory,
      for (final r in requests) ...[
        r.kind,
        '${r.julianDay}',
        '${r.body}',
        '${r.flags}',
      ],
    ]);
    if (lines.length != requests.length) {
      throw StateError(
        'calc_grid printed ${lines.length} lines for ${requests.length} '
        'requests',
      );
    }
    return lines;
  }
}

void _refuseEphePathVariable() {
  if (Platform.environment.keys.any(
    (name) => name.toUpperCase() == 'SE_EPHE_PATH',
  )) {
    throw StateError('unset the environment variable SE_EPHE_PATH');
  }
}
