// ZOD-ABT-001: the release build wrapper (tool/build_release.dart). It sets the
// compile-time build date (UTC) and runs the pinned SDK's `flutter build`.
// Nothing here spawns a process: `runBuild` takes the starter as a parameter.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/build_release.dart';

typedef _Call = ({String exe, List<String> args, String cwd});

void main() {
  group('buildDateFor', () {
    test('is the UTC calendar date', () {
      expect(
        buildDateFor(DateTime.utc(2026, 12, 23, 23, 59, 59)),
        '2026-12-23',
      );
      expect(buildDateFor(DateTime.utc(2026, 12, 24)), '2026-12-24');
    });

    test('converts a non-UTC time to UTC first', () {
      // 01:00 at +02:00 is 23:00 UTC the day before.
      final t = DateTime.parse('2026-12-24T01:00:00+02:00');
      expect(buildDateFor(t), '2026-12-23');
    });

    test('pads month and day', () {
      expect(buildDateFor(DateTime.utc(2026, 1, 9)), '2026-01-09');
    });
  });

  group('sourceDateEpoch', () {
    test('is null when unset or empty', () {
      expect(sourceDateEpoch(null), isNull);
      expect(sourceDateEpoch(''), isNull);
    });

    test('is the UTC time of a valid integer', () {
      expect(sourceDateEpoch('1798070400'), DateTime.utc(2026, 12, 24));
    });

    for (final bad in ['abc', '-1', '1.5', '12 ']) {
      test('is an error for "$bad"', () {
        expect(() => sourceDateEpoch(bad), throwsFormatException);
      });
    }
  });

  group('buildArguments', () {
    test('appends the define after the caller arguments', () {
      expect(
        buildArguments(['apk', '--release', '--split-per-abi'], '2026-12-23'),
        [
          'apk',
          '--release',
          '--split-per-abi',
          '--dart-define=ZODIANN_BUILD_DATE=2026-12-23',
        ],
      );
    });

    test('passes other defines and Gradle properties through', () {
      final out = buildArguments([
        'apk',
        '--dart-define=NFR001_LOCALE=en',
        '-PzodiannDeviceTest=true',
      ], '2026-12-23');
      expect(out, contains('--dart-define=NFR001_LOCALE=en'));
      expect(out, contains('-PzodiannDeviceTest=true'));
    });

    for (final refused in <List<String>>[
      ['--dart-define=ZODIANN_BUILD_DATE=x'],
      ['--dart-define', 'ZODIANN_BUILD_DATE=x'],
      ['--dart-define-from-file=f.json'],
      ['--dart-define-from-file', 'f.json'],
      ['--build-name=2.0.0'],
      ['--build-name', '2.0.0'],
      ['--build-number=5'],
      ['--build-number', '5'],
    ]) {
      test('refuses ${refused.join(' ')}', () {
        expect(
          () => buildArguments(['apk', ...refused], '2026-12-23'),
          throwsFormatException,
        );
      });
    }
  });

  group('runBuild', () {
    final calls = <_Call>[];
    final out = <String>[];
    final err = <String>[];

    setUp(() {
      calls.clear();
      out.clear();
      err.clear();
    });

    Future<int> run(
      List<String> args, {
      int exitCode = 0,
      Map<String, String> env = const {},
      bool sdk = true,
      bool windows = false,
      DateTime? now,
    }) => runBuild(
      args,
      repoRoot: '/repo',
      now: () => now ?? DateTime.utc(2026, 12, 23, 23, 59, 59),
      env: env,
      isWindows: windows,
      fileExists: (path) => sdk,
      start: (exe, a, cwd) async {
        calls.add((exe: exe, args: a, cwd: cwd));
        return exitCode;
      },
      out: out.add,
      err: err.add,
    );

    test('runs the pinned flutter build in apps/astro_mobile', () async {
      expect(await run(['apk', '--release']), 0);
      expect(calls, hasLength(1));
      expect(calls.single.exe, '/repo/.fvm/flutter_sdk/bin/flutter');
      expect(calls.single.cwd, '/repo/apps/astro_mobile');
      expect(calls.single.args, [
        'build',
        'apk',
        '--release',
        '--dart-define=ZODIANN_BUILD_DATE=2026-12-23',
      ]);
    });

    test('uses flutter.bat on Windows', () async {
      await run(['apk'], windows: true);
      expect(calls.single.exe, '/repo/.fvm/flutter_sdk/bin/flutter.bat');
    });

    test('prints the date it passes', () async {
      await run(['apk']);
      expect(out.join('\n'), contains('ZODIANN_BUILD_DATE=2026-12-23'));
    });

    test('returns the build exit code', () async {
      expect(await run(['apk'], exitCode: 0), 0);
      expect(await run(['apk'], exitCode: 7), 7);
    });

    test('SOURCE_DATE_EPOCH wins over the clock', () async {
      await run(['apk'], env: {'SOURCE_DATE_EPOCH': '1798070400'});
      expect(calls.single.args.last, endsWith('=2026-12-24'));
    });

    test('a bad SOURCE_DATE_EPOCH fails without building', () async {
      expect(await run(['apk'], env: {'SOURCE_DATE_EPOCH': 'soon'}), isNonZero);
      expect(calls, isEmpty);
      expect(err.join('\n'), contains('SOURCE_DATE_EPOCH'));
    });

    test('a refused argument fails without building', () async {
      expect(await run(['apk', '--build-number=5']), isNonZero);
      expect(calls, isEmpty);
      expect(err.join('\n'), contains('--build-number'));
    });

    test('a missing pinned SDK fails, naming it, with no fallback', () async {
      expect(await run(['apk'], sdk: false), isNonZero);
      expect(calls, isEmpty);
      expect(err.join('\n'), contains('.fvm/flutter_sdk'));
      expect(err.join('\n'), contains('no fallback'));
    });
  });
}
