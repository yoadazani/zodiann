// ZOD-UI-015: self-tests of the golden harness. The `comparator` group is
// plain `test(...)`, not `testWidgets`: decoding an image needs real async.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/golden_comparator.dart';
import '../support/golden_harness.dart';
import '../support/load_bundled_fonts.dart';

/// A 4 × 4 PNG filled with [fill], with the pixel at (1, 1) set to [dot].
Future<Uint8List> _png(ui.Color fill, {ui.Color? dot}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 4, 4), ui.Paint()..color = fill);
  if (dot != null) {
    canvas.drawRect(
      const ui.Rect.fromLTWH(1, 1, 1, 1),
      ui.Paint()..color = dot,
    );
  }
  final image = await recorder.endRecording().toImage(4, 4);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// The error [future] fails with, or null. Awaiting here keeps the tester's
/// guarded calls from overlapping `expectLater`.
Future<Object?> _thrown(Future<Object?> future) async {
  try {
    await future;
  } on Object catch (error) {
    return error;
  }
  return null;
}

void main() {
  group('comparator', () {
    late Directory dir;
    late Uri testFile;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('golden_cmp_');
      testFile = Uri.file('${dir.path}/component_goldens_test.dart');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    ZodiannGoldenComparator comparator([Map<String, String>? env]) =>
        ZodiannGoldenComparator(testFile, environment: env ?? const {});

    Future<Uri> writeGolden(String relative, Uint8List bytes) async {
      File('${dir.path}/$relative')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
      return Uri.parse(relative);
    }

    test('identical bytes compare equal', () async {
      final bytes = await _png(const ui.Color(0xFF202020));
      final key = await writeGolden(
        'images/ZodiannBanner/a.dark-en.png',
        bytes,
      );
      expect(await comparator().compare(bytes, key), isTrue);
    });

    test('one differing pixel throws a FlutterError', () async {
      final golden = await _png(const ui.Color(0xFF202020));
      final other = await _png(
        const ui.Color(0xFF202020),
        dot: const ui.Color(0xFF212020),
      );
      final key = await writeGolden(
        'images/ZodiannBanner/a.dark-en.png',
        golden,
      );
      await expectLater(
        comparator().compare(other, key),
        throwsA(isA<FlutterError>()),
      );
    });

    test('a missing golden throws', () async {
      final bytes = await _png(const ui.Color(0xFF202020));
      await expectLater(
        comparator().compare(bytes, Uri.parse('images/ZodiannBanner/none.png')),
        throwsA(anything),
      );
    });

    test('an update without a reason is refused and names the tool', () async {
      final bytes = await _png(const ui.Color(0xFF202020));
      await expectLater(
        comparator().update(
          Uri.parse('images/ZodiannBanner/a.dark-en.png'),
          bytes,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('tool/goldens/update.dart'),
          ),
        ),
      );
    });

    test('an update with a reason writes the bytes', () async {
      final bytes = await _png(const ui.Color(0xFF202020));
      await comparator({'ZODIANN_GOLDEN_UPDATE_REASON': 'a design change'})
          .update(Uri.parse('images/ZodiannBanner/a.dark-en.png'), bytes);
      expect(
        File('${dir.path}/images/ZodiannBanner/a.dark-en.png')
            .readAsBytesSync(),
        bytes,
      );
    });

    test('failure files are kept per component', () async {
      final golden = await _png(const ui.Color(0xFF202020));
      final other = await _png(const ui.Color(0xFF303030));
      final banner = await writeGolden(
        'images/ZodiannBanner/states.dark-en.png',
        golden,
      );
      final tag = await writeGolden(
        'images/ZodiannTag/states.dark-en.png',
        golden,
      );
      for (final key in [banner, tag]) {
        await expectLater(
          comparator().compare(other, key),
          throwsA(isA<FlutterError>()),
        );
      }
      for (final component in ['ZodiannBanner', 'ZodiannTag']) {
        expect(
          File('${dir.path}/failures/$component/states.dark-en_testImage.png')
              .existsSync(),
          isTrue,
          reason: component,
        );
      }
    });
  });

  group('harness', () {
    setUpAll(loadBundledFonts);

    GoldenSpec spec(List<GoldenCase> cases, {List<String>? covers}) =>
        GoldenSpec(
          component: 'ZodiannButton',
          covers: covers ?? ['ZodiannButton'],
          cases: cases,
        );

    GoldenCase buttonCase(String id, {bool focusFirst = false}) => GoldenCase(
      id: id,
      focusFirst: focusFirst,
      build: (combo, copy) =>
          ZodiannButton(label: copy.pick('Save', 'שמירה'), onPressed: () {}),
    );

    test('there are exactly four combinations, with their names', () {
      expect(GoldenCombo.values.map((c) => c.name), [
        'dark-en',
        'dark-he',
        'light-en',
        'light-he',
      ]);
      expect(GoldenCombo.darkHe.hebrew, isTrue);
      expect(GoldenCombo.lightEn.hebrew, isFalse);
    });

    test('the plan names one test per case and combination', () {
      final plan = goldenPlan(
        spec([buttonCase('states'), buttonCase('focus')]),
        isWindows: true,
        environment: const {},
      );
      expect(plan.skipReason, isNull);
      expect(plan.testNames, hasLength(8));
      expect(plan.testNames.first, 'ZodiannButton states dark-en');
      expect(plan.testNames.last, 'ZodiannButton focus light-he');
    });

    test('off Windows the plan skips with a reason, and fails on CI', () {
      final plan = goldenPlan(
        spec([buttonCase('states')]),
        isWindows: false,
        environment: const {},
      );
      expect(plan.skipReason, contains('Windows'));
      expect(
        () => goldenPlan(
          spec([buttonCase('states')]),
          isWindows: false,
          environment: const {'CI': 'true'},
        ),
        throwsStateError,
      );
    });

    testWidgets('a covered class the case does not build is named', (
      tester,
    ) async {
      final s = spec([buttonCase('states')], covers: ['ZodiannTag']);
      final error = await _thrown(
        renderGoldenImage(tester, s, s.cases.first, GoldenCombo.darkEn),
      );
      expect(error, isA<StateError>());
      expect((error! as StateError).message, contains('ZodiannTag'));
    });

    testWidgets('a focus case where nothing can take focus fails the render', (
      tester,
    ) async {
      final s = GoldenSpec(
        component: 'ZodiannButton',
        covers: const ['ZodiannButton'],
        cases: [
          GoldenCase(
            id: 'focus',
            focusFirst: true,
            build: (combo, copy) =>
                const ZodiannButton(label: 'Off', onPressed: null),
          ),
        ],
      );
      final error = await _thrown(
        renderGoldenImage(tester, s, s.cases.first, GoldenCombo.darkEn),
      );
      expect(error, isA<StateError>());
      expect((error! as StateError).message, contains('focus'));
    });

    testWidgets('an overflow in a narrow Hebrew cell fails the render', (
      tester,
    ) async {
      final s = GoldenSpec(
        component: 'Overflow',
        covers: const [],
        cases: [
          GoldenCase(
            id: 'states',
            size: const Size(60, 40),
            build: (combo, copy) => Row(
              children: [
                Text(copy.pick('Save the chart', 'שמירת התרשים הנוכחי כקובץ')),
              ],
            ),
          ),
        ],
      );
      final error = await _thrown(
        renderGoldenImage(tester, s, s.cases.first, GoldenCombo.darkHe),
      );
      expect(error, isA<FlutterError>());
    });

    testWidgets('each combination draws differently, and so does focus', (
      tester,
    ) async {
      final s = spec([
        buttonCase('states'),
        buttonCase('focus', focusFirst: true),
      ]);
      final bytes = <String, Uint8List>{};
      for (final c in s.cases) {
        for (final combo in GoldenCombo.values) {
          bytes["${c.id} ${combo.name}"] = (await renderGoldenBytes(
            tester,
            s,
            c,
            combo,
          ));
        }
      }
      final keys = bytes.keys.toList();
      for (var i = 0; i < keys.length; i++) {
        for (var j = i + 1; j < keys.length; j++) {
          expect(
            bytes[keys[i]],
            isNot(orderedEquals(bytes[keys[j]]!)),
            reason: '${keys[i]} must differ from ${keys[j]}',
          );
        }
      }
    });
  });
}
