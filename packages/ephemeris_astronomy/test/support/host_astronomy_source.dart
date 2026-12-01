// ZOD-TST-017: the app's AstronomyEphemeris adapter over the project's shim and
// the vendored astronomy-engine compiled on the host (tool/state_grid.c). Needs
// gcc on the PATH. The library is compiled once and reached through a process,
// so a first pass records the calls the adapter makes, one run of state_grid
// answers them, and a second pass replays the answers to the adapter.
import 'dart:io';

import 'package:astro_core/astro_core.dart' show Body, EphemerisResult;
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart'
    show
        AstronomyEphemeris,
        BodyState,
        BodyStateSource,
        daysSinceJ2000,
        shimBodyIds;

/// Runs a program to its end, as [Process.runSync] does.
typedef ProcessRunner = ProcessResult Function(
  String executable,
  List<String> arguments,
);

/// One call the adapter makes: the shim's Universal Time entry (kind `ut`) or
/// its Terrestrial Time entry (`tt`), in days since J2000, for a shim body id.
typedef HostRequest = ({String kind, double days, int body});

/// The adapter's results, and what it asked the library for each.
typedef HostAstronomyRun = ({
  Map<(Body, DateTime), EphemerisResult> results,
  Map<(Body, DateTime), HostRequest> requests,
});

/// Records the call; the state it answers is thrown away.
final class _Recording implements BodyStateSource {
  HostRequest? request;

  /// Any state the adapter can derive a speed from.
  static const _unused = BodyState(
    longitude: 0,
    x: 1,
    y: 0,
    z: 0,
    vx: 0,
    vy: 0,
    vz: 0,
  );

  @override
  BodyState bodyState(Body body, DateTime utc) {
    request = (kind: 'ut', days: daysSinceJ2000(utc), body: shimBodyIds[body]!);
    return _unused;
  }

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) {
    request = (kind: 'tt', days: ttDaysSinceJ2000, body: shimBodyIds[body]!);
    return _unused;
  }
}

/// Answers each call with the library's answer to the same request.
final class _Replay implements BodyStateSource {
  const _Replay(this._answers);

  final Map<HostRequest, BodyState> _answers;

  @override
  BodyState bodyState(Body body, DateTime utc) =>
      _answers[(
        kind: 'ut',
        days: daysSinceJ2000(utc),
        body: shimBodyIds[body]!,
      )]!;

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) =>
      _answers[(kind: 'tt', days: ttDaysSinceJ2000, body: shimBodyIds[body]!)]!;
}

BodyState _parse(String line) => BodyState.fromBuffer([
  for (final field in line.split(' ')) double.parse(field),
]);

/// state_grid compiled once, from the sources under the package root, answering
/// any number of runs.
final class HostAstronomyLibrary {
  /// Compiles the tool of the package at [packageRoot].
  ///
  /// Throws [StateError] if compiling exits non-zero; leaves no build folder
  /// then, or when [run] throws (for example `gcc` cannot start).
  HostAstronomyLibrary(Uri packageRoot, {ProcessRunner run = Process.runSync})
    : _run = run,
      _workDir = Directory.systemTemp.createTempSync('astronomy_host_tool') {
    var compiled = false;
    try {
      final native = packageRoot.resolve('../../native/astronomy_c/');
      final compile = run('gcc', [
        '-O1',
        '-std=gnu99',
        '-I',
        native.toFilePath(),
        '-I',
        native.resolve('upstream').toFilePath(),
        '-o',
        _executable,
        packageRoot.resolve('tool/state_grid.c').toFilePath(),
        native.resolve('zodiann_astronomy_shim.c').toFilePath(),
        '-lm',
      ]);
      if (compile.exitCode != 0) {
        throw StateError('gcc failed:\n${compile.stdout}\n${compile.stderr}');
      }
      compiled = true;
    } finally {
      if (!compiled) delete();
    }
  }

  final ProcessRunner _run;
  final Directory _workDir;

  String get _executable =>
      '${_workDir.path}${Platform.pathSeparator}state_grid';

  /// The adapter's position of each body (a physical body, not the node) at its
  /// instant, inside the covered range.
  ///
  /// Throws [StateError] if a pair needs no library call, if the C tool fails or
  /// if it prints other than one line per request.
  HostAstronomyRun adapterPositions(List<(Body, DateTime)> asks) {
    final recording = _Recording();
    final recorder = AstronomyEphemeris(source: recording);
    final requests = <(Body, DateTime), HostRequest>{};
    for (final (body, utc) in asks) {
      recording.request = null;
      recorder.position(body, utc);
      requests[(body, utc)] =
          recording.request ??
          (throw StateError('no library call for ${body.name} at $utc'));
    }

    final lines = _answer(requests.values.toList());
    final adapter = AstronomyEphemeris(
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

  /// Removes the build folder.
  void delete() => _workDir.deleteSync(recursive: true);

  /// One run for all of [requests]: Dart's shortest double text reads back
  /// exactly.
  List<String> _answer(List<HostRequest> requests) {
    final result = _run(_executable, [
      for (final r in requests) ...[r.kind, '${r.days}', '${r.body}'],
    ]);
    if (result.exitCode != 0) {
      throw StateError('state_grid failed: ${result.stderr}');
    }
    final lines = [
      for (final line in (result.stdout as String).split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    if (lines.length != requests.length) {
      throw StateError(
        'state_grid printed ${lines.length} lines for ${requests.length} '
        'requests',
      );
    }
    return lines;
  }
}
