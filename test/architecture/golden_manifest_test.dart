// ZOD-UI-015: the golden manifest and the update tool. Pure Dart, so it runs
// in the `Core` job on Ubuntu: a golden PNG edited by hand (or regenerated
// without `tool/goldens/update.dart`) no longer matches its recorded hash.
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

import '../../tool/goldens/golden_manifest.dart';
import '../../tool/goldens/update.dart';

const _imagesPath = 'packages/shared_ui/test/goldens/images';
const _manifestPath = 'packages/shared_ui/test/goldens/MANIFEST.sha256';

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

/// A temp repository root with the golden folders of the real layout.
class _Repo {
  _Repo() : root = Directory.systemTemp.createTempSync('golden_tool_') {
    images.createSync(recursive: true);
  }

  final Directory root;
  Directory get images => Directory('${root.path}/$_imagesPath');
  File get manifest => File('${root.path}/$_manifestPath');
  File get log =>
      File('${root.path}/packages/shared_ui/test/goldens/UPDATES.md');

  void png(String relative, List<int> bytes) {
    final file = File('${images.path}/$relative')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    expect(file.existsSync(), isTrue);
  }

  void writeManifest() =>
      manifest.writeAsStringSync(renderManifest(hashImages(images)));

  void dispose() => root.deleteSync(recursive: true);
}

UpdateArgs _args(List<String> a, {bool windows = true}) =>
    parseUpdateArgs(a, isWindows: windows);

void main() {
  group('manifest functions', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('golden_hash_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('hashImages lists only the PNGs, sorted, with their sha256', () {
      File('${dir.path}/b.png').writeAsBytesSync([1, 2, 3]);
      Directory('${dir.path}/A').createSync();
      File('${dir.path}/A/a.png').writeAsBytesSync([4, 5]);
      File('${dir.path}/notes.txt').writeAsStringSync('ignored');
      final hashes = hashImages(dir);
      expect(hashes.keys.toList(), ['A/a.png', 'b.png']);
      expect(hashes['b.png'], _sha([1, 2, 3]));
      expect(hashes['A/a.png'], _sha([4, 5]));
    });

    test('hashImages of a missing directory is empty', () {
      expect(hashImages(Directory('${dir.path}/none')), isEmpty);
    });

    test('renderManifest and parseManifest round-trip', () {
      final hashes = {
        'A/a.png': _sha([4]),
        'b.png': _sha([1]),
      };
      final text = renderManifest(hashes);
      expect(text, endsWith('\n'));
      expect(text.split('\n').first, '${_sha([4])}  A/a.png');
      expect(parseManifest(text), hashes);
    });

    test('parseManifest rejects an unsorted manifest', () {
      final text = '${_sha([1])}  b.png\n${_sha([2])}  a.png\n';
      expect(() => parseManifest(text), throwsFormatException);
    });

    test('parseManifest rejects a short hash', () {
      expect(() => parseManifest('abc  a.png\n'), throwsFormatException);
    });

    test('diffManifests reports added, changed and removed paths', () {
      final before = {'a.png': 'h1', 'b.png': 'h2', 'c.png': 'h3'};
      final after = {'a.png': 'h1', 'b.png': 'h9', 'd.png': 'h4'};
      final diff = diffManifests(before, after);
      expect(diff.added, ['d.png']);
      expect(diff.changed, ['b.png']);
      expect(diff.removed, ['c.png']);
    });

    test('formatUpdateEntry names the date, the reason and every path', () {
      final entry = formatUpdateEntry(
        date: DateTime.utc(2026, 12, 19),
        reason: 'because the banner padding changed',
        diff: (added: ['n.png'], changed: ['c.png'], removed: ['r.png']),
      );
      expect(entry, contains('2026-12-19'));
      expect(entry, contains('because the banner padding changed'));
      for (final path in ['n.png', 'c.png', 'r.png']) {
        expect(entry, contains(path));
      }
    });
  });

  group('parseUpdateArgs and flutterTestArguments', () {
    test('a missing or blank reason is a usage error', () {
      expect(() => _args([]), throwsA(isA<UsageError>()));
      expect(() => _args(['--reason', '  ']), throwsA(isA<UsageError>()));
    });

    test('a non-Windows host is a usage error for an update', () {
      expect(
        () => _args(['--reason', 'x'], windows: false),
        throwsA(isA<UsageError>()),
      );
    });

    test('--only and --flutter are read', () {
      final a = _args(['--reason', 'why', '--only', 'ZodiannBanner']);
      expect(a.reason, 'why');
      expect(a.only, 'ZodiannBanner');
      expect(
        _args(['--reason', 'w', '--flutter', 'C:/f/flutter.bat']).flutter,
        'C:/f/flutter.bat',
      );
    });

    test('the flutter test arguments, with and without --only', () {
      const runner = 'test/goldens/component_goldens_test.dart';
      expect(flutterTestArguments(_args(['--reason', 'w'])), [
        'test',
        '--update-goldens',
        runner,
      ]);
      expect(
        flutterTestArguments(
          _args(['--reason', 'w', '--only', 'ZodiannBanner']),
        ),
        ['test', '--update-goldens', runner, '--plain-name', 'ZodiannBanner '],
      );
    });

    test('adopt is allowed on any host', () {
      final a = _args(['--adopt', 'dir', '--reason', 'w'], windows: false);
      expect(a.adoptDir, 'dir');
    });
  });

  group('runUpdate', () {
    late _Repo repo;
    setUp(() => repo = _Repo());
    tearDown(() => repo.dispose());

    test('a failing child leaves the manifest and the log untouched', () async {
      repo.png('A/a.png', [1]);
      repo.writeManifest();
      final before = repo.manifest.readAsStringSync();
      final code = await runUpdate(
        _args(['--reason', 'why', '--flutter', 'f']),
        repoRoot: repo.root,
        runProcess: (_, _, _) async {
          repo.png('A/a.png', [9]);
          return 1;
        },
      );
      expect(code, 1);
      expect(repo.manifest.readAsStringSync(), before);
      expect(repo.log.existsSync(), isFalse);
    });

    test(
      'a PNG deleted since the manifest was written is logged as removed',
      () async {
        repo.png('A/a.png', [1]);
        repo.png('A/b.png', [2]);
        repo.writeManifest();
        File('${repo.images.path}/A/b.png').deleteSync();
        final code = await runUpdate(
          _args(['--reason', 'the b case was renamed', '--flutter', 'f']),
          repoRoot: repo.root,
          now: DateTime.utc(2026, 12, 19),
          runProcess: (_, _, _) async => 0,
        );
        expect(code, 0);
        expect(
          parseManifest(repo.manifest.readAsStringSync()),
          hashImages(repo.images),
        );
        final log = repo.log.readAsStringSync();
        expect(log, contains('A/b.png'));
        expect(log, contains('Removed'));
      },
    );

    test('a PNG changed outside the tool is logged by the next run', () async {
      repo.png('A/a.png', [1]);
      repo.writeManifest();
      repo.png('A/a.png', [7]);
      final code = await runUpdate(
        _args(['--reason', 'why', '--flutter', 'f']),
        repoRoot: repo.root,
        now: DateTime.utc(2026, 12, 19),
        runProcess: (_, _, _) async => 0,
      );
      expect(code, 0);
      expect(repo.log.readAsStringSync(), contains('A/a.png'));
    });

    test('a child that changes an image rewrites both files', () async {
      repo.png('A/a.png', [1]);
      repo.writeManifest();
      final code = await runUpdate(
        _args(['--reason', 'why the banner moved', '--flutter', 'f']),
        repoRoot: repo.root,
        now: DateTime.utc(2026, 12, 19),
        runProcess: (_, _, _) async {
          repo.png('A/a.png', [2]);
          repo.png('A/b.png', [3]);
          return 0;
        },
      );
      expect(code, 0);
      expect(
        parseManifest(repo.manifest.readAsStringSync()),
        hashImages(repo.images),
      );
      final log = repo.log.readAsStringSync();
      expect(log, contains('why the banner moved'));
      expect(log, contains('A/a.png'));
      expect(log, contains('A/b.png'));
    });

    test(
      'a child that changes nothing leaves the log byte-identical',
      () async {
        repo.png('A/a.png', [1]);
        repo.writeManifest();
        repo.log.writeAsStringSync('# Updates\n');
        final manifestBefore = repo.manifest.readAsBytesSync();
        final code = await runUpdate(
          _args(['--reason', 'no change check', '--flutter', 'f']),
          repoRoot: repo.root,
          runProcess: (_, _, _) async => 0,
        );
        expect(code, 0);
        expect(repo.log.readAsStringSync(), '# Updates\n');
        expect(repo.manifest.readAsBytesSync(), manifestBefore);
      },
    );

    test('the reason is in the environment, not on the command line', () async {
      repo.png('A/a.png', [1]);
      repo.writeManifest();
      List<String>? command;
      Map<String, String>? env;
      String? cwd;
      await runUpdate(
        _args(['--reason', 'secret-reason-text', '--flutter', 'flutter.bat']),
        repoRoot: repo.root,
        runProcess: (c, e, w) async {
          command = c;
          env = e;
          cwd = w;
          return 0;
        },
      );
      expect(env!['ZODIANN_GOLDEN_UPDATE_REASON'], 'secret-reason-text');
      expect(command!.join(' '), isNot(contains('secret-reason-text')));
      expect(command!.first, 'flutter.bat');
      expect(cwd, endsWith('packages/shared_ui'));
    });

    group('--adopt', () {
      late Directory artifact;
      setUp(
        () => artifact = Directory.systemTemp.createTempSync('golden_art_'),
      );
      tearDown(() => artifact.deleteSync(recursive: true));

      Future<int> adopt(List<String> extra) => runUpdate(
        _args(['--adopt', artifact.path, ...extra], windows: false),
        repoRoot: repo.root,
        now: DateTime.utc(2026, 12, 19),
      );

      test('copies a _testImage.png over an existing golden', () async {
        repo.png('ZodiannBanner/states.dark-en.png', [1]);
        repo.writeManifest();
        File('${artifact.path}/ZodiannBanner/states.dark-en_testImage.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync([7, 7]);
        final code = await adopt(['--reason', 'adopt the runner render']);
        expect(code, 0);
        expect(
          File('${repo.images.path}/ZodiannBanner/states.dark-en.png')
              .readAsBytesSync(),
          [7, 7],
        );
        expect(
          parseManifest(repo.manifest.readAsStringSync()),
          hashImages(repo.images),
        );
        final log = repo.log.readAsStringSync();
        expect(log, contains('adopt'));
        expect(log, contains('ZodiannBanner/states.dark-en.png'));
      });

      test('an unknown file exits 64 and changes nothing', () async {
        repo.png('ZodiannBanner/states.dark-en.png', [1]);
        repo.writeManifest();
        final manifestBefore = repo.manifest.readAsBytesSync();
        File('${artifact.path}/ZodiannBanner/other.dark-en_testImage.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync([7]);
        final code = await adopt(['--reason', 'why']);
        expect(code, 64);
        expect(
          File('${repo.images.path}/ZodiannBanner/states.dark-en.png')
              .readAsBytesSync(),
          [1],
        );
        expect(repo.manifest.readAsBytesSync(), manifestBefore);
        expect(repo.log.existsSync(), isFalse);
      });

      test('an empty directory exits 64', () async {
        expect(await adopt(['--reason', 'why']), 64);
      });

      test('a missing reason is a usage error (main exits 64)', () {
        expect(
          () => _args(['--adopt', artifact.path], windows: false),
          throwsA(isA<UsageError>()),
        );
      });
    });
  });

  group('the committed goldens', () {
    test('MANIFEST.sha256 equals the PNG bytes on disk', () {
      final images = Directory(_imagesPath);
      final manifest = File(_manifestPath);
      final recorded = manifest.existsSync()
          ? parseManifest(manifest.readAsStringSync())
          : <String, String>{};
      expect(
        hashImages(images),
        recorded,
        reason:
            'a golden changed without tool/goldens/update.dart; '
            'see docs/ui-goldens.md',
      );
    });
  });
}
