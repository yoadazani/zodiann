import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:feature_square/feature_square.dart'
    show SquareExportView, squareExportSize, squareStateProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show WheelExportView, wheelExportWidth;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme, ImageExportFormat, imagePdfBytesFromBands;
import 'package:shared_ui/shared_ui.dart';

import '../../localization/app_localizations_delegates.dart';
import '../../settings/date_order_store.dart';

/// The screen whose main panel an image shows (ZOD-XLS-015).
enum ImageExportTarget {
  /// The zodiac wheel.
  wheel,

  /// The Square of Nine.
  square,
}

/// The longest side of an exported image, in pixels. A larger square is drawn
/// at a lower pixel ratio instead of a larger bitmap.
const int maxImageSide = 4096;

/// The most the wheel image is tall, in logical pixels; it is as tall as its
/// content needs, up to this.
const double _wheelMaxHeight = 1700;

/// Renders [target] as the PNG or the PDF bytes of its main panel, drawn in
/// [theme] whatever theme the app is showing, in [locale]'s language and
/// typography, from the state of [container] (ZOD-XLS-015).
///
/// The panel's export view is built in a tree of its own (the theme, language,
/// text style and background are given here, not inherited), so the image never
/// depends on the screen it came from. The render runs on the calling isolate:
/// it is one frame of a widget tree. The PDF's compression runs on another.
///
/// Throws what the render throws, such as a view that fails to build. A failed
/// render is never returned as a picture.
typedef ImageRenderer = Future<Uint8List> Function({
  required ImageExportTarget target,
  required ExportImageTheme theme,
  required ImageExportFormat format,
  required ProviderContainer container,
  required Locale locale,
  required ui.FlutterView view,
});

/// The app's [ImageRenderer]; tests override it.
final Provider<ImageRenderer> imageRendererProvider = Provider<ImageRenderer>(
  // The export controller loads the language data first (imagePreloadProvider),
  // so the renderer it uses starts without waiting for anything.
  (ref) => renderLoadedScreenImage,
);

/// Loads the language data an image of [locale] needs (the app's localization
/// delegates). Once it has loaded, building the image's tree reads it without
/// waiting, so the render starts in the same synchronous step as the export's
/// own state reads (ZOD-XLS-015: the file name and the picture come from one
/// state).
typedef ImagePreload = Future<void> Function(Locale locale);

/// The app's [ImagePreload]; tests override it.
final Provider<ImagePreload> imagePreloadProvider = Provider<ImagePreload>(
  (ref) => preloadImageLocalizations,
);

/// The default [ImagePreload]: every delegate that supports [locale] loads it.
Future<void> preloadImageLocalizations(Locale locale) async {
  for (final delegate in appLocalizationsDelegates) {
    if (delegate.isSupported(locale)) await delegate.load(locale);
  }
}

/// [renderLoadedScreenImage] after loading the language data itself: for a
/// caller that did not. See [ImageRenderer].
Future<Uint8List> renderScreenImage({
  required ImageExportTarget target,
  required ExportImageTheme theme,
  required ImageExportFormat format,
  required ProviderContainer container,
  required Locale locale,
  required ui.FlutterView view,
}) async {
  await preloadImageLocalizations(locale);
  return renderLoadedScreenImage(
    target: target,
    theme: theme,
    format: format,
    container: container,
    locale: locale,
    view: view,
  );
}

/// The default [ImageRenderer]. See [ImageRenderer]. The language data for
/// [locale] must have loaded ([preloadImageLocalizations]): nothing is awaited
/// before the panel's tree is built and the screen's state read in that same
/// synchronous step, which is what lets the caller name the file from the same
/// state (ZOD-XLS-015).
Future<Uint8List> renderLoadedScreenImage({
  required ImageExportTarget target,
  required ExportImageTheme theme,
  required ImageExportFormat format,
  required ProviderContainer container,
  required Locale locale,
  required ui.FlutterView view,
}) async {
  final (image, ratio) = await renderScreenToImage(
    target: target,
    theme: theme,
    container: container,
    locale: locale,
    view: view,
  );
  try {
    return switch (format) {
      ImageExportFormat.png => _bytes(
        await image.toByteData(format: ui.ImageByteFormat.png),
      ),
      // The pixels are read a band of rows at a time and compressed as they
      // come, so the 4,000 by 4,000 bitmap of a large square is never held
      // whole, and never copied to the compressing isolate whole.
      ImageExportFormat.pdf => await imagePdfBytesFromBands(
        widthPx: image.width,
        heightPx: image.height,
        // One logical pixel is one point.
        pageWidthPt: image.width / ratio,
        pageHeightPt: image.height / ratio,
        readBand: (top, rows) => _readBand(image, top, rows),
      ),
    };
  } finally {
    image.dispose();
  }
}

/// Draws [target]'s main panel as one image, in [theme], and the pixel ratio it
/// was drawn at. The caller disposes the image. The language data for [locale]
/// must have loaded ([preloadImageLocalizations]); nothing is awaited before the
/// tree is built. See [renderLoadedScreenImage].
Future<(ui.Image, double)> renderScreenToImage({
  required ImageExportTarget target,
  required ExportImageTheme theme,
  required ProviderContainer container,
  required Locale locale,
  required ui.FlutterView view,
}) async {
  final (Widget panel, Size size, bool fitHeight) = switch (target) {
    ImageExportTarget.wheel => (
      const WheelExportView(),
      const Size(wheelExportWidth, _wheelMaxHeight),
      true,
    ),
    ImageExportTarget.square => () {
      final state = container.read(squareStateProvider);
      return (
        const SquareExportView(),
        squareExportSize(state.mode, state.size),
        false,
      );
    }(),
  };
  final ratio = math.min(2.0, maxImageSide / math.max(size.width, size.height));
  final image = await renderWidgetToImage(
    view: view,
    logicalSize: size,
    pixelRatio: ratio,
    fitHeight: fitHeight,
    widget: imageExportTree(
      container: container,
      locale: locale,
      theme: theme,
      size: size,
      pixelRatio: ratio,
      panel: panel,
    ),
  );
  return (image, ratio);
}

/// The straight RGBA pixels of [rows] rows of [image] from row [top]: the band
/// is drawn one to one (no scaling, no smoothing) into an image of its own.
Future<Uint8List> _readBand(ui.Image image, int top, int rows) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    image,
    Rect.fromLTWH(0, top.toDouble(), image.width.toDouble(), rows.toDouble()),
    Rect.fromLTWH(0, 0, image.width.toDouble(), rows.toDouble()),
    ui.Paint()
      ..filterQuality = ui.FilterQuality.none
      ..isAntiAlias = false,
  );
  final picture = recorder.endRecording();
  ui.Image? band;
  try {
    band = await picture.toImage(image.width, rows);
    return _bytes(
      await band.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
    );
  } finally {
    band?.dispose();
    picture.dispose();
  }
}

TextDirection _directionOf(Locale locale) =>
    const {'he', 'ar', 'fa', 'ur'}.contains(locale.languageCode)
    ? TextDirection.rtl
    : TextDirection.ltr;

Uint8List _bytes(ByteData? data) {
  if (data == null) throw StateError('the image could not be encoded');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// The tree [panel] is drawn in. It stands outside the app's `MaterialApp`, so
/// it carries what the app gives every screen: the providers, the language, the
/// text direction, the theme and the saved English date order (L-12), without
/// which an exported square would show day-first cells on a month-first screen.
@visibleForTesting
Widget imageExportTree({
  required ProviderContainer container,
  required Locale locale,
  required ExportImageTheme theme,
  required Size size,
  required double pixelRatio,
  required Widget panel,
}) {
  final themeData = withZodiannScript(switch (theme) {
    ExportImageTheme.light => ZodiannTheme.porcelain,
    ExportImageTheme.dark => ZodiannTheme.graphite,
  }, ZodiannScript.forLocale(locale));
  final surfaces = themeData.extension<ZodiannSurfaces>()!;
  return UncontrolledProviderScope(
    container: container,
    child: Localizations(
      locale: locale,
      delegates: appLocalizationsDelegates,
      child: Directionality(
        textDirection: _directionOf(locale),
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: pixelRatio,
            textScaler: TextScaler.noScaling,
          ),
          child: Theme(
            data: themeData,
            child: DateOrderScope(
              order: container.read(dateOrderProvider),
              child: ColoredBox(
                color: surfaces.surface,
                child: DefaultTextStyle(
                  style: (themeData.textTheme.bodyMedium ?? const TextStyle())
                      .copyWith(color: surfaces.text),
                  child: panel,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
