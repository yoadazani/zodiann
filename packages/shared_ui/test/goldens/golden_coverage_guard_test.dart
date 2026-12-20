// ZOD-UI-015, criterion 2: every public shared_ui widget has golden coverage
// in all four combinations, and a new public widget cannot be added without
// it. Reads the library source as text (docs/ui-goldens.md, "Adding a
// component"), then checks the goldens on disk.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import '../support/golden_coverage.dart';
import '../support/golden_harness.dart';
import 'specs/all_specs.dart';
import 'specs/exclusions.dart';

String _posix(String p) => p.replaceAll(r'\', '/');

void main() {
  group('discovery', () {
    test('finds stateless, stateful, generic and split headers', () {
      const source = '''
class ZodiannA extends StatelessWidget {}
final class ZodiannB<T> extends StatefulWidget {}
class ZodiannPanel
    extends StatelessWidget {}
class ZodiannBar extends StatelessWidget implements PreferredSizeWidget {}
class ZodiannOther extends Object implements PreferredSizeWidget {}
''';
      expect(discoverPublicWidgets(source), {
        'ZodiannA',
        'ZodiannB',
        'ZodiannPanel',
        'ZodiannBar',
        'ZodiannOther',
      });
    });

    test('ignores comments, private classes and non-widgets', () {
      const source = '''
// class ZodiannGhost extends StatelessWidget {}
/* class ZodiannBlock extends StatelessWidget {} */
/// class ZodiannDoc extends StatelessWidget {}
class _Private extends StatelessWidget {}
final class Bar extends ChangeNotifier {}
class Painter extends CustomPainter {}
''';
      expect(discoverPublicWidgets(source), isEmpty);
    });

    final declared = {
      'src/widgets/a.dart': {'A', 'AHead'},
      'src/widgets/b.dart': {'B'},
      'src/widgets/hidden.dart': {'Hidden'},
    };

    test('a plain export contributes every widget of its file', () {
      expect(exportedNames("export 'src/widgets/a.dart';", declared), {
        'A',
        'AHead',
      });
    });

    test('a multi-line show limits the result', () {
      const exports = '''
export 'src/widgets/a.dart'
    show A;
''';
      expect(exportedNames(exports, declared), {'A'});
    });

    test('a hide removes names', () {
      expect(
        exportedNames("export 'src/widgets/a.dart' hide AHead;", declared),
        {'A'},
      );
    });

    test('a file with a widget but no export clause is absent', () {
      final names = exportedNames("export 'src/widgets/b.dart';", declared);
      expect(names, {'B'});
      expect(names, isNot(contains('Hidden')));
    });

    test('a double-quoted export clause is read', () {
      expect(exportedNames('export "src/widgets/a.dart";', declared), {
        'A',
        'AHead',
      });
    });
  });

  group('discoverRepositoryWidgets', () {
    late Directory lib;

    setUp(() {
      lib = Directory.systemTemp.createTempSync('golden_lib_');
      Directory('${lib.path}/src/widgets/forms').createSync(recursive: true);
    });

    tearDown(() => lib.deleteSync(recursive: true));

    void write(String path, String source) =>
        File('${lib.path}/$path').writeAsStringSync(source);

    const widget =
        'class ZodiannDateField extends StatelessWidget { const ZodiannDateField(); }';

    test('finds a widget in a subfolder, exported with double quotes', () {
      write('src/widgets/forms/zodiann_date_field.dart', widget);
      write(
        'shared_ui.dart',
        'export "src/widgets/forms/zodiann_date_field.dart";',
      );
      expect(discoverRepositoryWidgets(lib), {'ZodiannDateField'});
    });

    test('finds a widget outside widgets and icons', () {
      Directory('${lib.path}/src/theme').createSync(recursive: true);
      write('src/theme/zodiann_swatch.dart', widget);
      write('shared_ui.dart', "export 'src/theme/zodiann_swatch.dart';");
      expect(discoverRepositoryWidgets(lib), {'ZodiannDateField'});
    });

    test('an exported file that cannot be read fails loudly', () {
      write('shared_ui.dart', "export 'src/widgets/missing.dart';");
      expect(() => discoverRepositoryWidgets(lib), throwsStateError);
    });

    test('package and dart exports are not files of this library', () {
      write('shared_ui.dart', "export 'package:meta/meta.dart';");
      expect(discoverRepositoryWidgets(lib), isEmpty);
    });
  });

  group('coverageProblems', () {
    test('an uncovered widget is named with the instruction', () {
      final problems = coverageProblems(
        discovered: {'A', 'B'},
        covered: {'A'},
        exclusions: const {},
      );
      expect(problems, hasLength(1));
      expect(problems.single, contains('B'));
      expect(problems.single, contains('docs/ui-goldens.md'));
    });

    test('an honest exclusion is accepted', () {
      expect(
        coverageProblems(
          discovered: {'A', 'B'},
          covered: {'A'},
          exclusions: const {'B': 'drawn by A in every one of its goldens'},
        ),
        isEmpty,
      );
    });

    test('a dishonest exclusion is reported', () {
      final problems = coverageProblems(
        discovered: {'A', 'B'},
        covered: {'A'},
        exclusions: const {
          'A': 'a reason that is long enough here',
          'B': 'short',
          'C': 'a reason that is long enough here',
        },
      );
      expect(problems, hasLength(3));
      expect(
        problems.join('\n'),
        allOf(contains('A'), contains('B'), contains('C')),
      );
    });

    test('a covered name that is not a public widget is reported', () {
      final problems = coverageProblems(
        discovered: {'A'},
        covered: {'A', 'Ghost'},
        exclusions: const {},
      );
      expect(problems.single, contains('Ghost'));
    });

    test('a clean input reports nothing', () {
      expect(
        coverageProblems(
          discovered: {'A'},
          covered: {'A'},
          exclusions: const {},
        ),
        isEmpty,
      );
    });
  });

  group('the repository', () {
    final discovered = discoverRepositoryWidgets(Directory('lib'));

    test('discovers the exported public widgets and not the internal ones', () {
      expect(
        discovered,
        containsAll([
          'ZodiannBanner',
          'ZodiannButton',
          'ZodiannDirectionalIcon',
          'ZodiannTableRow',
          'ZodiannTopBar',
        ]),
      );
      expect(discovered, isNot(contains('ZodiannPressable')));
      expect(discovered.length, greaterThanOrEqualTo(25));
    });

    test('every public widget is covered or excluded', () {
      final covered = {for (final s in allGoldenSpecs) ...s.covers};
      expect(
        coverageProblems(
          discovered: discovered,
          covered: covered,
          exclusions: goldenExclusions,
        ),
        isEmpty,
      );
    });
  });

  group('the goldens on disk', () {
    final images = Directory('test/goldens/images');
    String path(GoldenSpec s, GoldenCase c, GoldenCombo combo) =>
        '${images.path}/${s.component}/${c.id}.${combo.name}.png';

    test('every case has its four goldens and no orphan exists', () {
      final expected = {
        for (final s in allGoldenSpecs)
          for (final c in s.cases)
            for (final combo in GoldenCombo.values)
              _posix(File(path(s, c, combo)).absolute.path),
      };
      final present = images.existsSync()
          ? {
              for (final f in images.listSync(recursive: true))
                if (f is File && f.path.endsWith('.png'))
                  _posix(f.absolute.path),
            }
          : <String>{};
      expect(expected.difference(present), isEmpty, reason: 'missing goldens');
      expect(present.difference(expected), isEmpty, reason: 'orphan goldens');
    });

    test('dark differs from light, and English from Hebrew unless neutral', () {
      for (final s in allGoldenSpecs) {
        for (final c in s.cases) {
          Uint8List bytes(GoldenCombo combo) =>
              File(path(s, c, combo)).readAsBytesSync();
          for (final lang in [false, true]) {
            final dark = bytes(lang ? GoldenCombo.darkHe : GoldenCombo.darkEn);
            final light = bytes(
              lang ? GoldenCombo.lightHe : GoldenCombo.lightEn,
            );
            expect(
              dark,
              isNot(orderedEquals(light)),
              reason: '${s.component} ${c.id}: dark equals light',
            );
          }
          if (!c.languageNeutral) {
            for (final dark in [true, false]) {
              final en = bytes(dark ? GoldenCombo.darkEn : GoldenCombo.lightEn);
              final he = bytes(dark ? GoldenCombo.darkHe : GoldenCombo.lightHe);
              expect(
                en,
                isNot(orderedEquals(he)),
                reason: '${s.component} ${c.id}: English equals Hebrew',
              );
            }
          }
        }
      }
    });

    test('no golden is a single colour', () async {
      for (final s in allGoldenSpecs) {
        for (final c in s.cases) {
          for (final combo in GoldenCombo.values) {
            final bytes = File(path(s, c, combo)).readAsBytesSync();
            final codec = await ui.instantiateImageCodec(bytes);
            final image = (await codec.getNextFrame()).image;
            final data = (await image.toByteData())!;
            final first = data.getUint32(0);
            var distinct = false;
            for (var i = 4; i < data.lengthInBytes; i += 4) {
              if (data.getUint32(i) != first) {
                distinct = true;
                break;
              }
            }
            expect(
              distinct,
              isTrue,
              reason: '${s.component} ${c.id} ${combo.name} is blank',
            );
          }
        }
      }
    });
  });
}
