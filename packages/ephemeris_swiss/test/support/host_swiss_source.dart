// ZOD-TST-006: the app's SwissEphemeris adapter over the vendored library
// compiled on the host (tool/calc_grid.c). Needs gcc on the PATH. The library
// is reached through a process, so a first pass records the calls the adapter
// makes, one run of calc_grid answers them, and a second pass replays the
// answers to the adapter.
import 'dart:io';

import 'package:astro_core/astro_core.dart' show Body, EphemerisResult;
import 'package:ephemeris_swiss/ephemeris_swiss.dart'
    show SwissCalcResult, SwissCalculationSource, SwissEphemeris, julianDayUt;

import '../../tool/horizons/swiss_host.dart' show runSwissHostTool;

/// One call the adapter makes: `swe_calc_ut` (kind `ut`) or `swe_calc` (`tt`).
typedef HostRequest = ({String kind, double julianDay, int body, int flags});

/// The adapter's results, and what it asked the library for each.
typedef HostAdapterRun = ({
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

/// The adapter's position of each of [bodies] (physical bodies, not the node)
/// at each of [instants], with the library compiled from the source under
/// [packageRoot] reading [dataDirectory], by default the packaged files.
///
/// Throws [StateError] if `SE_EPHE_PATH` is set (it overrides the library's
/// data path), if a body needs no library call, or if the C tool fails.
HostAdapterRun hostAdapterPositions(
  Uri packageRoot,
  List<DateTime> instants,
  Iterable<Body> bodies, {
  String? dataDirectory,
}) {
  if (Platform.environment.keys.any(
    (name) => name.toUpperCase() == 'SE_EPHE_PATH',
  )) {
    throw StateError('unset the environment variable SE_EPHE_PATH');
  }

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

  // One process for all: Dart's shortest double text reads back exactly.
  final lines = runSwissHostTool(packageRoot, 'calc_grid.c', [
    dataDirectory ?? packageRoot.resolve('assets/ephe').toFilePath(),
    for (final r in requests.values) ...[
      r.kind,
      '${r.julianDay}',
      '${r.body}',
      '${r.flags}',
    ],
  ]);
  if (lines.length != requests.length) {
    throw StateError(
      'calc_grid printed ${lines.length} lines for ${requests.length} requests',
    );
  }

  final adapter = SwissEphemeris(
    source: _Replay(Map.fromIterables(requests.values, lines.map(_parse))),
  );
  return (
    results: {
      for (final (body, utc) in requests.keys)
        (body, utc): adapter.position(body, utc),
    },
    requests: requests,
  );
}
