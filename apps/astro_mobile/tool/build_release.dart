// ZOD-ABT-001 (plan D6): the release build wrapper. It sets the compile-time
// build date that the About screen shows and runs the pinned SDK's
// `flutter build`:
//
//   dart run apps/astro_mobile/tool/build_release.dart apk --release
//   dart run apps/astro_mobile/tool/build_release.dart apk --profile \
//     --target-platform android-arm64 -PzodiannDeviceTest=true
//
// The date is the UTC calendar date of the build: from SOURCE_DATE_EPOCH when
// that is set (reproducible builds), otherwise the build machine's clock at
// the start of the build. An Android release build made without it fails
// (android/app/build.gradle.kts). Imports only `dart:io`.
import 'dart:io';

/// The compile-time define the app reads (`lib/src/about/build_date.dart`).
const buildDateDefineName = 'ZODIANN_BUILD_DATE';

/// The UTC calendar date of [time] as `YYYY-MM-DD`.
String buildDateFor(DateTime time) {
  final t = time.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}';
}

/// The time named by a SOURCE_DATE_EPOCH value (seconds since the Unix epoch),
/// or null when it is unset or empty. A value that is not a non-negative
/// integer is an error, never a silent fallback to the clock.
DateTime? sourceDateEpoch(String? value) {
  if (value == null || value.isEmpty) return null;
  if (!RegExp(r'^\d+$').hasMatch(value)) {
    throw FormatException(
      'SOURCE_DATE_EPOCH must be a non-negative integer of seconds',
      value,
    );
  }
  return DateTime.fromMillisecondsSinceEpoch(
    int.parse(value) * 1000,
    isUtc: true,
  );
}

/// [args] with the build-date define appended. Refuses what would make the
/// build ambiguous or break the single source of the version: a second
/// ZODIANN_BUILD_DATE define in either form, `--dart-define-from-file` (its
/// content cannot be inspected cheaply), and `--build-name` / `--build-number`
/// (they override the pubspec version).
List<String> buildArguments(List<String> args, String date) {
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    final next = i + 1 < args.length ? args[i + 1] : '';
    final refused =
        arg.startsWith('--dart-define=$buildDateDefineName=') ||
        (arg == '--dart-define' && next.startsWith('$buildDateDefineName=')) ||
        arg == '--dart-define-from-file' ||
        arg.startsWith('--dart-define-from-file=') ||
        arg == '--build-name' ||
        arg.startsWith('--build-name=') ||
        arg == '--build-number' ||
        arg.startsWith('--build-number=');
    if (refused) {
      throw FormatException(
        'Refused: $arg. The wrapper sets $buildDateDefineName itself and the '
        'version comes only from the pubspec.',
        arg,
      );
    }
  }
  return [...args, '--dart-define=$buildDateDefineName=$date'];
}

/// Runs `flutter build [args]` with the build-date define and returns the exit
/// code. Everything it needs from the machine is a parameter, so the tests
/// spawn nothing: [start] runs a process with inherited output and returns its
/// exit code.
Future<int> runBuild(
  List<String> args, {
  required String repoRoot,
  required DateTime Function() now,
  required Map<String, String> env,
  required bool isWindows,
  required bool Function(String path) fileExists,
  required Future<int> Function(String exe, List<String> args, String cwd)
  start,
  required void Function(String message) out,
  required void Function(String message) err,
}) async {
  final String date;
  final List<String> flutterArgs;
  try {
    date = buildDateFor(sourceDateEpoch(env['SOURCE_DATE_EPOCH']) ?? now());
    flutterArgs = ['build', ...buildArguments(args, date)];
  } on FormatException catch (e) {
    err(e.message);
    return 2;
  }
  // The pinned SDK only, by path (never the FVM launcher, which can swallow
  // exit codes, and never a PATH or FLUTTER_ROOT fallback: a build with the
  // wrong SDK is worse than no build).
  final flutter =
      '$repoRoot/.fvm/flutter_sdk/bin/flutter${isWindows ? '.bat' : ''}';
  if (!fileExists(flutter)) {
    err(
      'The pinned Flutter SDK is missing: expected $flutter '
      '(.fvm/flutter_sdk; run `fvm install`). There is no fallback to '
      'another Flutter.',
    );
    return 1;
  }
  out('$buildDateDefineName=$date');
  return start(flutter, flutterArgs, '$repoRoot/apps/astro_mobile');
}

Future<void> main(List<String> args) async {
  // `Platform.script` is only valid here, in the tool's own `main`.
  final repoRoot = File.fromUri(Platform.script).parent.parent.parent.parent;
  exit(
    await runBuild(
      args,
      repoRoot: repoRoot.path.replaceAll(r'\', '/'),
      now: DateTime.now,
      env: Platform.environment,
      isWindows: Platform.isWindows,
      fileExists: (path) => File(path).existsSync(),
      start: (exe, a, cwd) async {
        final process = await Process.start(
          exe,
          a,
          workingDirectory: cwd,
          mode: ProcessStartMode.inheritStdio,
          // `flutter.bat` needs a shell on Windows.
          runInShell: Platform.isWindows,
        );
        return process.exitCode;
      },
      out: stdout.writeln,
      err: stderr.writeln,
    ),
  );
}
