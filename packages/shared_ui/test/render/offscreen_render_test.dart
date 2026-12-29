import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

Future<Uint8List> _pixels(WidgetTester tester, ui.Image image) async {
  final data = await tester.runAsync(image.toByteData);
  return data!.buffer.asUint8List();
}

List<int> _at(Uint8List px, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return [px[i], px[i + 1], px[i + 2], px[i + 3]];
}

/// The error [renderWidgetToImage] throws for [widget], or null. Caught inside
/// `runAsync`, which would otherwise report it as the test's own failure.
Future<Object?> _errorOf(WidgetTester tester, Widget widget) async =>
    tester.runAsync<Object?>(() async {
      try {
        (await renderWidgetToImage(
          view: tester.view,
          widget: widget,
          logicalSize: const Size(10, 10),
          pixelRatio: 1,
        )).dispose();
        return null;
      } on Object catch (error) {
        return error;
      }
    });

class _Probe extends StatefulWidget {
  const _Probe(this.onDispose);
  final VoidCallback onDispose;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 2, height: 2);
}

class _Throws extends StatelessWidget {
  const _Throws();
  @override
  Widget build(BuildContext context) => throw StateError('build failed');
}

void main() {
  testWidgets('renders a colored box at pixelRatio 2', (tester) async {
    final image = (await tester.runAsync(
      () => renderWidgetToImage(
        view: tester.view,
        widget: const Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(color: Color(0xFFFF0000)),
        ),
        logicalSize: const Size(10, 10),
        pixelRatio: 2,
      ),
    ))!;
    expect((image.width, image.height), (20, 20));
    final px = await _pixels(tester, image);
    expect(_at(px, 20, 10, 10), [255, 0, 0, 255]);
    image.dispose();
  });

  testWidgets('fitHeight takes the height the content needs, up to the size', (
    tester,
  ) async {
    Future<ui.Image> render(double contentHeight, double maxHeight) async =>
        (await tester.runAsync(
          () => renderWidgetToImage(
            view: tester.view,
            widget: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SizedBox(
                      width: 10,
                      height: contentHeight,
                      child: const ColoredBox(color: Color(0xFF00FF00)),
                    ),
                  ),
                ],
              ),
            ),
            logicalSize: Size(10, maxHeight),
            pixelRatio: 2,
            fitHeight: true,
          ),
        ))!;
    final short = await render(6, 100);
    expect((short.width, short.height), (20, 12));
    short.dispose();
    final capped = await render(300, 100);
    expect((capped.width, capped.height), (20, 200));
    capped.dispose();
  });

  testWidgets('lays the widget out at the given logical size', (tester) async {
    final image = (await tester.runAsync(
      () => renderWidgetToImage(
        view: tester.view,
        widget: const Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: Color(0xFFFFFFFF),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 5,
                height: 5,
                child: ColoredBox(color: Color(0xFF0000FF)),
              ),
            ),
          ),
        ),
        logicalSize: const Size(20, 10),
        pixelRatio: 1,
      ),
    ))!;
    final px = await _pixels(tester, image);
    expect(_at(px, 20, 2, 2), [0, 0, 255, 255]);
    expect(_at(px, 20, 12, 2), [255, 255, 255, 255]);
    image.dispose();
  });

  testWidgets('uses the theme it is wrapped in', (tester) async {
    final image = (await tester.runAsync(
      () => renderWidgetToImage(
        view: tester.view,
        widget: Directionality(
          textDirection: TextDirection.ltr,
          child: Theme(
            data: ZodiannTheme.graphite,
            child: Builder(
              builder: (context) =>
                  ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
            ),
          ),
        ),
        logicalSize: const Size(4, 4),
        pixelRatio: 1,
      ),
    ))!;
    final px = await _pixels(tester, image);
    final c = ZodiannTheme.graphite.scaffoldBackgroundColor;
    expect(_at(px, 4, 1, 1), [
      (c.r * 255).round(),
      (c.g * 255).round(),
      (c.b * 255).round(),
      255,
    ]);
    image.dispose();
  });

  testWidgets('a bare Text uses the caller\'s DefaultTextStyle', (
    tester,
  ) async {
    Future<Uint8List> render(Widget child) async {
      final image = (await tester.runAsync(
        () => renderWidgetToImage(
          view: tester.view,
          widget: Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(color: const Color(0xFFFFFFFF), child: child),
          ),
          logicalSize: const Size(80, 30),
          pixelRatio: 1,
        ),
      ))!;
      final px = await _pixels(tester, image);
      image.dispose();
      return px;
    }

    final styled = await render(
      const DefaultTextStyle(
        style: TextStyle(color: Color(0xFF000000), fontSize: 20),
        child: Text('Hi'),
      ),
    );
    final fallback = await render(const Text('Hi'));
    expect(styled, isNot(equals(fallback)));
  });

  testWidgets('unmounts the tree, with and without an error', (tester) async {
    var disposed = 0;
    Widget tree({required bool throws}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [_Probe(() => disposed++), if (throws) const _Throws()],
      ),
    );

    await tester.runAsync(
      () => renderWidgetToImage(
        view: tester.view,
        widget: tree(throws: false),
        logicalSize: const Size(10, 10),
        pixelRatio: 1,
      ),
    );
    expect(disposed, 1);

    expect(await _errorOf(tester, tree(throws: true)), isA<StateError>());
    expect(disposed, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a layout error is thrown, not reported', (tester) async {
    final error = await _errorOf(
      tester,
      Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(
          builder: (context, constraints) => throw StateError('layout'),
        ),
      ),
    );
    expect(error, isA<StateError>());
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejects a zero size and a NaN ratio', (tester) async {
    expect(
      () => renderWidgetToImage(
        view: tester.view,
        widget: const SizedBox(),
        logicalSize: Size.zero,
        pixelRatio: 1,
      ),
      throwsArgumentError,
    );
    expect(
      () => renderWidgetToImage(
        view: tester.view,
        widget: const SizedBox(),
        logicalSize: const Size(1, 1),
        pixelRatio: double.nan,
      ),
      throwsArgumentError,
    );
  });

  group('a size that is not a whole number of device pixels', () {
    Future<void> expectOpaque(WidgetTester tester, ui.Image image) async {
      final px = await _pixels(tester, image);
      var translucent = 0;
      for (var i = 3; i < px.length; i += 4) {
        if (px[i] != 255) translucent++;
      }
      expect(translucent, 0, reason: '${image.width}x${image.height} image');
    }

    testWidgets(
      'is drawn out to the whole pixel, the last row and column too',
      (tester) async {
        final image = (await tester.runAsync(
          () => renderWidgetToImage(
            view: tester.view,
            widget: const ColoredBox(color: Color(0xFFCC3300)),
            logicalSize: const Size(10.3, 7.2),
            pixelRatio: 2,
          ),
        ))!;
        // 20.6 by 14.4 device pixels: 21 by 15 whole ones.
        expect(image.width, 21);
        expect(image.height, 15);
        await expectOpaque(tester, image);
        image.dispose();
      },
    );

    testWidgets('a content-height render does too', (tester) async {
      final image = (await tester.runAsync(
        () => renderWidgetToImage(
          view: tester.view,
          widget: const ColoredBox(
            color: Color(0xFFCC3300),
            child: SizedBox(width: 10.3, height: 5.3),
          ),
          logicalSize: const Size(10.3, 40),
          pixelRatio: 1.5,
          fitHeight: true,
        ),
      ))!;
      // 15.45 by 7.95 device pixels: 16 by 8 whole ones.
      expect(image.width, 16);
      expect(image.height, 8);
      await expectOpaque(tester, image);
      image.dispose();
    });

    for (final ratio in [4096 / 3959, 4096 / 4001, 1.7, 1.01, 4 / 3, 1.0346]) {
      testWidgets('keeps the whole-pixel size at a ratio of $ratio', (
        tester,
      ) async {
        const width = 1979.5;
        const height = 2048.3;
        final image = (await tester.runAsync(
          () => renderWidgetToImage(
            view: tester.view,
            widget: const ColoredBox(color: Color(0xFFCC3300)),
            logicalSize: const Size(width, height),
            pixelRatio: ratio,
          ),
        ))!;
        // The size the image would have had, not one pixel more.
        expect(image.width, (width * ratio).ceil());
        expect(image.height, (height * ratio).ceil());
        await expectOpaque(tester, image);
        image.dispose();
      });
    }
  });
}
