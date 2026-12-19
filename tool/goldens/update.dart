// ZOD-UI-015: the only sanctioned way to regenerate or adopt the golden
// images (docs/ui-goldens.md).
//
//   dart run tool/goldens/update.dart --reason "<why>" [--only <Component>]
//       [--flutter <path to flutter.bat>]
//   dart run tool/goldens/update.dart --adopt <artifact dir> --reason "<why>"
//
// Runs `flutter test --update-goldens` in packages/shared_ui with the reason
// in the child's environment (the comparator refuses an update without it),
// then rewrites MANIFEST.sha256 and appends an UPDATES.md entry, only when
// the child succeeded and an image changed.
import 'dart:io';

import 'golden_manifest.dart';

const _goldens = 'packages/shared_ui/test/goldens';
const _runner = 'test/goldens/component_goldens_test.dart';

/// A mistake in the command line or in an adopted artifact (exit code 64).
class UsageError implements Exception {
  UsageError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The parsed command line.
class UpdateArgs {
  UpdateArgs({required this.reason, this.only, this.flutter, this.adoptDir});

  final String reason;
  final String? only;
  final String? flutter;
  final String? adoptDir;
}

/// Parses [args]. A blank reason is a usage error, and so is an update (not
/// an adopt) on a host that is not Windows.
UpdateArgs parseUpdateArgs(List<String> args, {required bool isWindows}) {
  String? reason;
  String? only;
  String? flutter;
  String? adopt;
  for (var i = 0; i < args.length; i++) {
    final flag = args[i];
    String value() {
      if (i + 1 >= args.length) throw UsageError('$flag needs a value');
      return args[++i];
    }

    switch (flag) {
      case '--reason':
        reason = value();
      case '--only':
        only = value();
      case '--flutter':
        flutter = value();
      case '--adopt':
        adopt = value();
      default:
        throw UsageError('unknown argument $flag');
    }
  }
  if (reason == null || reason.trim().isEmpty) {
    throw UsageError('--reason "<why>" is required');
  }
  if (adopt == null && !isWindows) {
    throw UsageError(
      'goldens are generated on Windows only (docs/ui-goldens.md)',
    );
  }
  return UpdateArgs(
    reason: reason.trim(),
    only: only,
    flutter: flutter,
    adoptDir: adopt,
  );
}

/// The arguments of the `flutter` child.
List<String> flutterTestArguments(UpdateArgs args) => [
  'test',
  '--update-goldens',
  _runner,
  if (args.only != null) ...['--plain-name', '${args.only} '],
];

/// Runs [command] in [workingDirectory] with [env] added to the parent
/// environment, and returns its exit code.
typedef RunProcess = Future<int> Function(
  List<String> command,
  Map<String, String> env,
  String workingDirectory,
);

Future<int> _inheritStdio(
  List<String> command,
  Map<String, String> env,
  String workingDirectory,
) async {
  final process = await Process.start(
    command.first,
    command.sublist(1),
    environment: env,
    workingDirectory: workingDirectory,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}

const _failureKinds = ['masterImage', 'isolatedDiff', 'maskedDiff'];

/// Runs the update or the adopt. Returns the exit code: 0, 64 for a usage
/// error, or the child's code.
Future<int> runUpdate(
  UpdateArgs args, {
  Directory? repoRoot,
  DateTime? now,
  RunProcess? runProcess,
}) async {
  final root = (repoRoot ?? Directory.current).absolute.path.replaceAll(
    r'\',
    '/',
  );
  final images = Directory('$root/$_goldens/images');
  final manifest = File('$root/$_goldens/MANIFEST.sha256');
  final log = File('$root/$_goldens/UPDATES.md');
  // What the last update recorded, not what is on disk now: a PNG that was
  // deleted or changed since then is part of this update's diff.
  final before = manifest.existsSync()
      ? parseManifest(manifest.readAsStringSync())
      : <String, String>{};

  try {
    if (args.adoptDir != null) {
      _adopt(Directory(args.adoptDir!), images);
    } else {
      final flutter = args.flutter ?? _defaultFlutter(root);
      final code = await (runProcess ?? _inheritStdio)(
        [flutter, ...flutterTestArguments(args)],
        {'ZODIANN_GOLDEN_UPDATE_REASON': args.reason},
        '$root/packages/shared_ui',
      );
      if (code != 0) {
        final drift = diffManifests(before, hashImages(images));
        final paths = [...drift.added, ...drift.changed, ...drift.removed];
        if (paths.isNotEmpty) {
          stderr.writeln(
            'The run failed, so the manifest and the log were not touched, but '
            'these images differ from the manifest: ${paths.join(', ')}. '
            'Fix the failure and run the tool again.',
          );
        }
        return code;
      }
    }
  } on UsageError catch (error) {
    stderr.writeln(error.message);
    return 64;
  }

  final after = hashImages(images);
  final diff = diffManifests(before, after);
  if (diff.added.isEmpty && diff.changed.isEmpty && diff.removed.isEmpty) {
    stdout.writeln('no change');
    return 0;
  }
  manifest.writeAsStringSync(renderManifest(after));
  final entry = formatUpdateEntry(
    date: now ?? DateTime.now(),
    reason: args.reason,
    diff: diff,
    adopt: args.adoptDir != null,
  );
  final existing = log.existsSync()
      ? log.readAsStringSync()
      : '# Golden updates\n\n';
  log.writeAsStringSync('$existing$entry');
  stdout.writeln(entry);
  return 0;
}

String _defaultFlutter(String root) {
  final bundled = File('$root/.fvm/flutter_sdk/bin/flutter.bat');
  if (Platform.isWindows && bundled.existsSync()) return bundled.path;
  final unix = File('$root/.fvm/flutter_sdk/bin/flutter');
  if (!Platform.isWindows && unix.existsSync()) return unix.path;
  return 'flutter';
}

/// Copies `<dir>/<Component>/<case>.<combo>_testImage.png` over
/// `images/<Component>/<case>.<combo>.png`, only onto a golden that exists.
/// Checks every file before it copies any.
void _adopt(Directory artifact, Directory images) {
  if (!artifact.existsSync()) {
    throw UsageError('${artifact.path} is not a directory');
  }
  final base = artifact.absolute.path.replaceAll(r'\', '/');
  final copies = <File, File>{};
  for (final entity in artifact.listSync(recursive: true)) {
    if (entity is! File) continue;
    final relative = entity.absolute.path
        .replaceAll(r'\', '/')
        .substring(base.length)
        .replaceFirst(RegExp('^/'), '');
    if (_failureKinds.any((kind) => relative.endsWith('_$kind.png'))) {
      continue;
    }
    final match = RegExp(r'^([^/]+)/(.+)_testImage\.png$').firstMatch(relative);
    if (match == null) {
      throw UsageError('not a failure image: $relative');
    }
    final target = File(
      '${images.path}/${match.group(1)}/${match.group(2)}.png',
    );
    if (!target.existsSync()) {
      throw UsageError('no golden for $relative');
    }
    copies[entity] = target;
  }
  if (copies.isEmpty) {
    throw UsageError('no _testImage.png files in ${artifact.path}');
  }
  copies.forEach(
    (source, target) => target.writeAsBytesSync(source.readAsBytesSync()),
  );
}

Future<void> main(List<String> arguments) async {
  final UpdateArgs args;
  try {
    args = parseUpdateArgs(arguments, isWindows: Platform.isWindows);
  } on UsageError catch (error) {
    stderr.writeln(error.message);
    exit(64);
  }
  exit(await runUpdate(args));
}
