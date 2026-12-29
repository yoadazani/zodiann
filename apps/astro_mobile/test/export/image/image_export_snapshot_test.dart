// ZOD-XLS-015: the file name and the picture of one image export come from the
// same state. The language data is loaded before the job starts, so a change of
// the screen's state while it loads is in both or in neither.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:feature_square/feature_square.dart'
    show
        squareClockProvider,
        squareExportSize,
        squareStateProvider,
        squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show
        wheelClockProvider,
        wheelEphemerisProvider,
        wheelStateProvider,
        wheelTimeZoneProvider;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/bundled_fonts.dart';

final _now = DateTime.utc(2026, 12, 29, 7, 5);
final _zone = FixedOffsetTimeZone(120);
final _en = lookupZodiannLocalizations(const Locale('en'));

class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      EphemerisSuccess(EclipticPosition(longitude: 0, speed: 1));

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

class _Delivery implements ExportDelivery {
  final saved = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    saved.add(file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.shared;
}

/// What the renderer saw of the state at the moment it was called.
class _Seen {
  int? squareSize;
  DateTime? wheelMoment;
}

({
  ProviderContainer container,
  _Delivery delivery,
  _Seen seen,
  Completer<void> gate,
})
_setup() {
  final delivery = _Delivery();
  final seen = _Seen();
  final gate = Completer<void>();
  final container = ProviderContainer(
    overrides: [
      wheelClockProvider.overrideWithValue(() => _now),
      wheelEphemerisProvider.overrideWithValue(_Port()),
      wheelTimeZoneProvider.overrideWithValue(_zone),
      squareClockProvider.overrideWithValue(() => _now),
      squareTimeZoneProvider.overrideWithValue(_zone),
      exportDeliveryProvider.overrideWithValue(delivery),
      // The language data takes as long as the test wants.
      imagePreloadProvider.overrideWithValue((_) => gate.future),
      imageRendererProvider.overrideWithValue(({
        required target,
        required theme,
        required format,
        required container,
        required locale,
        required view,
      }) async {
        // Read synchronously, as the real renderer's views do when they build.
        seen.squareSize = container.read(squareStateProvider).size;
        seen.wheelMoment = container.read(wheelStateProvider).moment;
        return Uint8List.fromList([1]);
      }),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, delivery: delivery, seen: seen, gate: gate);
}

void main() {
  setUpAll(loadPlexFonts);
  realRendererMain();
  test('a square resized while the language data loads is named and drawn '
      'as the new size', () async {
    final s = _setup();
    final before = s.container.read(squareStateProvider).size;
    final run = s.container
        .read(exportControllerProvider.notifier)
        .runImage(
          _en,
          ImageExportTarget.square,
          ExportImageTheme.light,
          ImageExportFormat.png,
        );
    final after = before == 21 ? 17 : 21;
    s.container.read(squareStateProvider.notifier).setSize(after);
    s.gate.complete();
    await run;
    expect(s.seen.squareSize, after);
    expect(s.delivery.saved.single.name, contains('_${after}x${after}_'));
  });

  test('a wheel moved while the language data loads is named for the moment '
      'it shows', () async {
    final s = _setup();
    s.container.read(wheelStateProvider);
    final run = s.container
        .read(exportControllerProvider.notifier)
        .runImage(
          _en,
          ImageExportTarget.wheel,
          ExportImageTheme.dark,
          ImageExportFormat.png,
        );
    final later = DateTime.utc(2026, 12, 30, 9, 15);
    s.container.read(wheelStateProvider.notifier).setMoment(later);
    s.gate.complete();
    await run;
    expect(s.seen.wheelMoment, later);
    // 09:15 UTC is 11:15 at UTC+2.
    expect(s.delivery.saved.single.name, contains('20261230-1115'));
  });

  test(
    'a language that fails to load ends in the error toast, not a file',
    () async {
      final s = _setup();
      s.gate.completeError(StateError('no data'));
      await s.container
          .read(exportControllerProvider.notifier)
          .runImage(
            _en,
            ImageExportTarget.square,
            ExportImageTheme.light,
            ImageExportFormat.png,
          );
      expect(s.delivery.saved, isEmpty);
      expect(s.seen.squareSize, isNull);
    },
  );

  test('a second export asked while the first loads does nothing', () async {
    final s = _setup();
    final controller = s.container.read(exportControllerProvider.notifier);
    final first = controller.runImage(
      _en,
      ImageExportTarget.square,
      ExportImageTheme.light,
      ImageExportFormat.png,
    );
    final second = controller.runImage(
      _en,
      ImageExportTarget.square,
      ExportImageTheme.dark,
      ImageExportFormat.pdf,
    );
    s.gate.complete();
    await Future.wait([first, second]);
    expect(s.delivery.saved, hasLength(1));
  });
}

// The same, with the real renderer: what it draws is what the name says, whatever
// microtask the change of state lands in after the language data has loaded.
void realRendererMain() {
  for (var hops = 0; hops <= 12; hops++) {
    testWidgets('with the real renderer, a resize $hops microtasks after the '
        'language data loaded is named and drawn as one size', (tester) async {
      final delivery = _Delivery();
      final gate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          wheelClockProvider.overrideWithValue(() => _now),
          wheelEphemerisProvider.overrideWithValue(_Port()),
          wheelTimeZoneProvider.overrideWithValue(_zone),
          squareClockProvider.overrideWithValue(() => _now),
          squareTimeZoneProvider.overrideWithValue(_zone),
          exportDeliveryProvider.overrideWithValue(delivery),
          imagePreloadProvider.overrideWithValue((_) => gate.future),
        ],
      );
      addTearDown(container.dispose);
      final before = container.read(squareStateProvider).size;
      final after = before == 21 ? 17 : 21;
      await tester.runAsync(() async {
        final run = container
            .read(exportControllerProvider.notifier)
            .runImage(
              _en,
              ImageExportTarget.square,
              ExportImageTheme.light,
              ImageExportFormat.png,
            );
        gate.complete();
        // The change lands after `hops` turns of the microtask queue.
        void hop(int left) {
          if (left == 0) {
            container.read(squareStateProvider.notifier).setSize(after);
          } else {
            scheduleMicrotask(() => hop(left - 1));
          }
        }

        hop(hops);
        await run;
      });
      final file = delivery.saved.single;
      final named = int.parse(
        RegExp(r'_(\d+)x\d+_').firstMatch(file.name)!.group(1)!,
      );
      final mode = container.read(squareStateProvider).mode;
      final expected = squareExportSize(mode, named);
      final ratio = math.min(2.0, 4096 / expected.longestSide);
      final codec = (await tester.runAsync(
        () => ui.instantiateImageCodec(Uint8List.fromList(file.bytes)),
      ))!;
      final frame = (await tester.runAsync(codec.getNextFrame))!;
      expect(frame.image.width, (expected.width * ratio).ceil());
      expect(frame.image.height, (expected.height * ratio).ceil());
      frame.image.dispose();
      codec.dispose();
    });
  }
}
