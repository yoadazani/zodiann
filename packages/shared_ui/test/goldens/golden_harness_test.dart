// ZOD-UI-015: self-tests of the golden harness. The `comparator` group is
// plain `test(...)`, not `testWidgets`: decoding an image needs real async.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter_test/flutter_test.dart';

import '../support/golden_comparator.dart';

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
}
