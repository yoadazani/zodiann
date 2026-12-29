import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Renders [widget] off screen, once, into an image of [logicalSize] at
/// [pixelRatio] (ZOD-XLS-015).
///
/// The widget is built in a private tree on a private `BuildOwner` and
/// `PipelineOwner`, laid out at exactly [logicalSize], painted, and captured
/// from a `RenderRepaintBoundary`; the tree is unmounted before the future
/// completes, so no ticker, timer or listener of the widget outlives it. The
/// caller owns the returned image and must dispose it.
///
/// **The tree has no ancestors.** Nothing is inherited from the screen the app
/// shows: the caller wraps [widget] in what it needs (`Directionality`,
/// `MediaQuery`, `Localizations`, `Theme`, a `DefaultTextStyle` and background,
/// a `ProviderScope`...). [view] is only the view the render view reports to
/// (the app's view; `tester.view` in a test).
///
/// Flutter reports build, layout and paint errors instead of throwing them,
/// and shows an error widget in their place, which would be captured as if it
/// were the picture. So `FlutterError.onError` is swapped for a collector while
/// the tree is built and painted, and the first collected error is thrown after
/// the unmount (a `StateError` wraps one that is not an `Exception`). Collected
/// errors are not also forwarded to the global handler.
///
/// With [fitHeight] the image is [logicalSize]'s width wide and as tall as the
/// widget needs, at most [logicalSize]'s height.
///
/// Throws [ArgumentError] for a size or ratio that is not positive and finite.
/// The build runs on the calling isolate (it is a widget tree); only the pixel
/// capture is done by the engine.
Future<ui.Image> renderWidgetToImage({
  required ui.FlutterView view,
  required Widget widget,
  required Size logicalSize,
  required double pixelRatio,
  bool fitHeight = false,
}) {
  if (!(logicalSize.width > 0 && logicalSize.width.isFinite) ||
      !(logicalSize.height > 0 && logicalSize.height.isFinite)) {
    throw ArgumentError.value(logicalSize, 'logicalSize', 'must be positive');
  }
  if (!(pixelRatio > 0 && pixelRatio.isFinite)) {
    throw ArgumentError.value(pixelRatio, 'pixelRatio', 'must be positive');
  }
  return _render(view, widget, logicalSize, pixelRatio, fitHeight);
}

Future<ui.Image> _render(
  ui.FlutterView view,
  Widget widget,
  Size logicalSize,
  double pixelRatio,
  bool fitHeight,
) async {
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;

  // The width is always exact. The height is exact too, unless the caller
  // asked for the content's own: then it is at most [logicalSize]'s.
  final constraints = fitHeight
      ? BoxConstraints(
          minWidth: logicalSize.width,
          maxWidth: logicalSize.width,
          maxHeight: logicalSize.height,
        )
      : BoxConstraints.tight(logicalSize);
  final boundary = RenderRepaintBoundary();
  final renderView = RenderView(
    view: view,
    configuration: ViewConfiguration(
      logicalConstraints: constraints,
      physicalConstraints: constraints * pixelRatio,
      devicePixelRatio: pixelRatio,
    ),
    child: boundary,
  );
  final pipeline = PipelineOwner()..rootNode = renderView;
  final owner = BuildOwner(focusManager: FocusManager());
  RenderObjectToWidgetElement<RenderBox>? root;
  ui.Image? image;
  try {
    renderView.prepareInitialFrame();
    root = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: widget,
    ).attachToRenderTree(owner);
    owner.buildScope(root);
    owner.finalizeTree();
    pipeline.flushLayout();
    // The image is a whole number of device pixels. A size that is not one
    // (10.3 logical pixels at a ratio of 2 is 20.6) would leave its last row
    // or column only partly covered, and so translucent: lay the tree out
    // again under the size rounded up, so the content's own background fills
    // the pixel.
    final laidOut = boundary.size;
    final snapped = Size(
      _wholePixels(laidOut.width, pixelRatio),
      _wholePixels(laidOut.height, pixelRatio),
    );
    if (snapped != laidOut) {
      final tight = BoxConstraints.tight(snapped);
      renderView.configuration = ViewConfiguration(
        logicalConstraints: tight,
        physicalConstraints: tight * pixelRatio,
        devicePixelRatio: pixelRatio,
      );
      pipeline.flushLayout();
    }
    pipeline
      ..flushCompositingBits()
      ..flushPaint();
    // Build, layout and paint are done; only they are collected. The await
    // below must not swallow an unrelated error of the live app.
    FlutterError.onError = previous;
    if (errors.isEmpty) {
      image = await boundary.toImage(pixelRatio: pixelRatio);
    }
  } finally {
    try {
      if (root != null) {
        RenderObjectToWidgetAdapter<RenderBox>(container: boundary)
            .attachToRenderTree(owner, root);
        owner.buildScope(root);
        owner.finalizeTree();
      }
    } on Object catch (error, stack) {
      errors.add(FlutterErrorDetails(exception: error, stack: stack));
    }
    pipeline.rootNode = null;
    renderView.child = null;
    boundary.dispose();
    renderView.dispose();
    owner.focusManager.dispose();
    FlutterError.onError = previous;
  }
  if (errors.isNotEmpty) {
    image?.dispose();
    final error = errors.first.exception;
    if (error is Exception) throw error;
    Error.throwWithStackTrace(
      StateError('$error'),
      errors.first.stack ?? StackTrace.current,
    );
  }
  return image!;
}

/// [length] logical pixels, rounded up to a whole number of device pixels at
/// [ratio], without the rounding error of the division taking it over: the
/// result times [ratio] never rounds up to one pixel more.
double _wholePixels(double length, double ratio) {
  final pixels = (length * ratio).ceil();
  var result = pixels / ratio;
  while ((result * ratio).ceil() > pixels) {
    result -= result * 1e-12;
  }
  return result;
}
