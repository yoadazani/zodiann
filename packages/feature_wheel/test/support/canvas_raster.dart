// ZOD-L10-005: the wheel canvas's own pixels, independent of where the page
// puts it. `WheelCanvas` builds a `RepaintBoundary` inside its `LayoutBuilder`;
// that boundary's image does not depend on the canvas's position (a crop of
// the page raster does: the same canvas drawn 490 px apart differs in about
// 50 anti-aliased tick pixels).
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The size and straight RGBA bytes of the [WheelCanvas]'s own repaint
/// boundary.
Future<({Size size, List<int> rgba})> canvasRaster(WidgetTester tester) async {
  final canvas = tester.renderObject(find.byType(WheelCanvas));
  RenderRepaintBoundary? found;
  void walk(RenderObject object) {
    if (found != null) return;
    if (object is RenderRepaintBoundary) {
      found = object;
      return;
    }
    object.visitChildren(walk);
  }

  canvas.visitChildren(walk);
  final boundary = found!;
  final image = (await tester.runAsync(boundary.toImage))!;
  final data = await tester.runAsync(image.toByteData);
  final size = Size(image.width.toDouble(), image.height.toDouble());
  image.dispose();
  return (size: size, rgba: data!.buffer.asUint8List());
}

/// How many pixels differ between two RGBA buffers of the same length.
int differingPixels(List<int> a, List<int> b) {
  expect(b.length, a.length, reason: 'the two rasters have different sizes');
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i] != b[i] ||
        a[i + 1] != b[i + 1] ||
        a[i + 2] != b[i + 2] ||
        a[i + 3] != b[i + 3]) {
      count++;
    }
  }
  return count;
}
