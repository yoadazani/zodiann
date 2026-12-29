// ZOD-XLS-015: the image export's render. It draws the screen's main panel in
// the theme it is asked for, whatever theme the app shows (criterion 2).
import 'dart:convert' show latin1;
import 'dart:io' show zlib;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:astro_mobile/src/localization/app_localizations_delegates.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart'
    show wheelClockProvider, wheelEphemerisProvider, wheelTimeZoneProvider;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, ThemeMode;
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme, ImageExportFormat;
import 'package:shared_ui/shared_ui.dart';

import '../../support/bundled_fonts.dart';

final _now = DateTime.utc(2026, 12, 29, 7, 5);

class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) => EphemerisSuccess(
    EclipticPosition(longitude: (body.index * 31.0) % 360, speed: 1),
  );

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

ProviderContainer _container() {
  final container = ProviderContainer(
    overrides: [
      wheelClockProvider.overrideWithValue(() => _now),
      wheelEphemerisProvider.overrideWithValue(_Port()),
      wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
      squareClockProvider.overrideWithValue(() => _now),
      squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

class _Decoded {
  _Decoded(this.width, this.height, this.rgba);
  final int width;
  final int height;
  final Uint8List rgba;

  Color at(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]);
  }

  /// The mean of the three colour channels over the whole image, 0 to 255.
  double get brightness {
    var sum = 0;
    for (var i = 0; i < rgba.length; i += 4) {
      sum += rgba[i] + rgba[i + 1] + rgba[i + 2];
    }
    return sum / (width * height * 3);
  }
}

Future<_Decoded> _decode(WidgetTester tester, Uint8List png) async {
  final codec = (await tester.runAsync(() => ui.instantiateImageCodec(png)))!;
  final frame = (await tester.runAsync(codec.getNextFrame))!;
  final data = (await tester.runAsync(frame.image.toByteData))!;
  final out = _Decoded(
    frame.image.width,
    frame.image.height,
    data.buffer.asUint8List(),
  );
  frame.image.dispose();
  codec.dispose();
  return out;
}

Future<Uint8List> _render(
  WidgetTester tester,
  ProviderContainer container, {
  required ImageExportTarget target,
  required ExportImageTheme theme,
  ImageExportFormat format = ImageExportFormat.png,
  Locale locale = const Locale('en'),
}) async => (await tester.runAsync(
  () => renderScreenImage(
    target: target,
    theme: theme,
    format: format,
    container: container,
    locale: locale,
    view: tester.view,
  ),
))!;

Color _surface(ExportImageTheme theme) =>
    (theme == ExportImageTheme.light
            ? ZodiannTheme.porcelain
            : ZodiannTheme.graphite)
        .extension<ZodiannSurfaces>()!
        .surface;

bool _same(Color a, Color b) =>
    (a.r * 255).round() == (b.r * 255).round() &&
    (a.g * 255).round() == (b.g * 255).round() &&
    (a.b * 255).round() == (b.b * 255).round();

/// Mounts a dark or light app, so every render happens while the app shows a
/// theme (it must make no difference).
Future<void> _showApp(WidgetTester tester, ThemeMode mode) => tester.pumpWidget(
  MaterialApp(
    theme: ZodiannTheme.porcelain,
    darkTheme: ZodiannTheme.graphite,
    themeMode: mode,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: ZodiannLocalizations.supportedLocales,
    home: const SizedBox(),
  ),
);

void main() {
  setUpAll(loadPlexFonts);

  for (final app in [ThemeMode.dark, ThemeMode.light]) {
    for (final export in ExportImageTheme.values) {
      testWidgets('the square is ${export.name} while the app is ${app.name}', (
        tester,
      ) async {
        await _showApp(tester, app);
        final container = _container();
        container.read(squareStateProvider.notifier)
          ..setMode(SquareMode.dates)
          ..setSize(9);
        final png = await _render(
          tester,
          container,
          target: ImageExportTarget.square,
          theme: export,
        );
        final image = await _decode(tester, png);
        final size = squareExportSize(SquareMode.dates, 9);
        final ratio = image.width / size.width;
        expect(ratio, 2);
        expect(image.height, (size.height * ratio).round());
        expect(_same(image.at(2, 2), _surface(export)), isTrue);
        expect(
          _same(image.at(image.width - 3, image.height - 3), _surface(export)),
          isTrue,
        );

        // A gap between two cells is the theme's `cell-line`.
        final geometry = SquareGridGeometry(
          side: 9,
          cellSize: squareExportCellSize(SquareMode.dates),
        );
        final left = (size.width - geometry.gridSize - 48) / 2 + 24;
        const top = 48.0;
        final gap = geometry.cellRect(0, 0);
        final x = ((left + gap.right + 0.5) * ratio).round();
        final y = ((top + gap.top + gap.height / 2) * ratio).round();
        final colors =
            (export == ExportImageTheme.light
                    ? ZodiannTheme.porcelain
                    : ZodiannTheme.graphite)
                .extension<SquareColors>()!;
        expect(_same(image.at(x, y), colors.cellLine), isTrue);
      });

      testWidgets('the wheel is ${export.name} while the app is ${app.name}', (
        tester,
      ) async {
        await _showApp(tester, app);
        final png = await _render(
          tester,
          _container(),
          target: ImageExportTarget.wheel,
          theme: export,
        );
        final image = await _decode(tester, png);
        expect(image.width, 2160);
        expect(image.height, greaterThan(1000));
        expect(image.height, lessThan(3400));
        expect(_same(image.at(2, 2), _surface(export)), isTrue);
        expect(_same(image.at(image.width - 3, 2), _surface(export)), isTrue);
      });
    }
  }

  testWidgets('a light image is brighter than a dark one, for both screens', (
    tester,
  ) async {
    await _showApp(tester, ThemeMode.dark);
    for (final target in ImageExportTarget.values) {
      final c = _container();
      final light = await _decode(
        tester,
        await _render(tester, c, target: target, theme: ExportImageTheme.light),
      );
      final dark = await _decode(
        tester,
        await _render(tester, c, target: target, theme: ExportImageTheme.dark),
      );
      expect(light.brightness, greaterThan(dark.brightness + 60));
    }
  });

  testWidgets('the 61 x 61 square fits the pixel cap', (tester) async {
    await _showApp(tester, ThemeMode.dark);
    final container = _container();
    container.read(squareStateProvider.notifier)
      ..setMode(SquareMode.datetime)
      ..setSize(61);
    final png = await _render(
      tester,
      container,
      target: ImageExportTarget.square,
      theme: ExportImageTheme.dark,
    );
    final image = await _decode(tester, png);
    expect(image.width <= maxImageSide && image.height <= maxImageSide, isTrue);
    expect(image.width, greaterThan(3000));
  });

  testWidgets('a PDF starts with the PDF header and is one page', (
    tester,
  ) async {
    await _showApp(tester, ThemeMode.dark);
    final bytes = await _render(
      tester,
      _container(),
      target: ImageExportTarget.wheel,
      theme: ExportImageTheme.light,
      format: ImageExportFormat.pdf,
    );
    final head = String.fromCharCodes(bytes.sublist(0, 8));
    expect(head, '%PDF-1.4');
    expect(String.fromCharCodes(bytes).contains('/Count 1'), isTrue);
  });

  for (final target in ImageExportTarget.values) {
    testWidgets(
      'the PDF of the ${target.name} holds exactly the PNG\'s pixels',
      (tester) async {
        await _showApp(tester, ThemeMode.dark);
        final container = _container();
        // A band is 128 rows: an image of several of them, the last one short.
        final png = await _decode(
          tester,
          await _render(
            tester,
            container,
            target: target,
            theme: ExportImageTheme.dark,
          ),
        );
        final pdf = await _render(
          tester,
          container,
          target: target,
          theme: ExportImageTheme.dark,
          format: ImageExportFormat.pdf,
        );
        final text = latin1.decode(pdf);
        expect(text, contains('/Width ${png.width} '));
        expect(text, contains('/Height ${png.height} '));
        final length = int.parse(
          RegExp(
            r'/Subtype /Image[^>]*?/Length (\d+)',
            dotAll: true,
          ).firstMatch(text)!.group(1)!,
        );
        final start =
            text.indexOf('stream\n', text.indexOf('/Subtype /Image')) + 7;
        expect(text.substring(start + length), startsWith('\nendstream'));
        final rgb = zlib.decode(pdf.sublist(start, start + length));
        expect(rgb, hasLength(png.width * png.height * 3));
        // The image is opaque, so the PDF's pixels are the PNG's, exactly.
        var differing = 0;
        for (var i = 0; i < png.width * png.height; i++) {
          if (rgb[i * 3] != png.rgba[i * 4] ||
              rgb[i * 3 + 1] != png.rgba[i * 4 + 1] ||
              rgb[i * 3 + 2] != png.rgba[i * 4 + 2]) {
            differing++;
          }
        }
        var translucent = 0;
        for (var i = 3; i < png.rgba.length; i += 4) {
          if (png.rgba[i] != 255) translucent++;
        }
        expect(translucent, 0, reason: 'every pixel of the image is opaque');
        expect(differing, 0);
      },
    );
  }

  testWidgets('Hebrew renders, and differs from English', (tester) async {
    await _showApp(tester, ThemeMode.dark);
    final c = _container();
    final he = await _render(
      tester,
      c,
      target: ImageExportTarget.wheel,
      theme: ExportImageTheme.dark,
      locale: const Locale('he'),
    );
    final en = await _render(
      tester,
      c,
      target: ImageExportTarget.wheel,
      theme: ExportImageTheme.dark,
    );
    expect(he, isNotEmpty);
    expect(he, isNot(equals(en)));
  });

  testWidgets('leaves no listener or frame behind', (tester) async {
    await _showApp(tester, ThemeMode.dark);
    final container = _container();
    final before = tester.binding.hasScheduledFrame;
    await _render(
      tester,
      container,
      target: ImageExportTarget.square,
      theme: ExportImageTheme.light,
    );
    expect(tester.binding.hasScheduledFrame, before);
    // A timer the render left running would fail the test at its end.
    // The providers can still be read and changed: nothing holds them.
    container.read(squareStateProvider.notifier).setSize(13);
    expect(container.read(squareStateProvider).size, 13);
  });
}
