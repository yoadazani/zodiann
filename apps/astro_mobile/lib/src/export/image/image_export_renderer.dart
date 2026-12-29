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
    show ExportImageTheme, ImageExportFormat, imagePdfBytes;
import 'package:shared_ui/shared_ui.dart';

import '../../localization/app_localizations_delegates.dart';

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
  (ref) => renderScreenImage,
);

/// The default [ImageRenderer]. See [ImageRenderer].
Future<Uint8List> renderScreenImage({
  required ImageExportTarget target,
  required ExportImageTheme theme,
  required ImageExportFormat format,
  required ProviderContainer container,
  required Locale locale,
  required ui.FlutterView view,
}) async {
  // The delegates load before the tree is built, so the one build finds them
  // ready (a delegate that has loaded a locale answers at once).
  for (final delegate in appLocalizationsDelegates) {
    if (delegate.isSupported(locale)) await delegate.load(locale);
  }
  final themeData = withZodiannScript(switch (theme) {
    ExportImageTheme.light => ZodiannTheme.porcelain,
    ExportImageTheme.dark => ZodiannTheme.graphite,
  }, ZodiannScript.forLocale(locale));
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
  final surfaces = themeData.extension<ZodiannSurfaces>()!;
  final direction = _directionOf(locale);

  final image = await renderWidgetToImage(
    view: view,
    logicalSize: size,
    pixelRatio: ratio,
    fitHeight: fitHeight,
    widget: UncontrolledProviderScope(
      container: container,
      child: Localizations(
        locale: locale,
        delegates: appLocalizationsDelegates,
        child: Directionality(
          textDirection: direction,
          child: MediaQuery(
            data: MediaQueryData(
              size: size,
              devicePixelRatio: ratio,
              textScaler: TextScaler.noScaling,
            ),
            child: Theme(
              data: themeData,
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
  try {
    return switch (format) {
      ImageExportFormat.png => _bytes(
        await image.toByteData(format: ui.ImageByteFormat.png),
      ),
      ImageExportFormat.pdf => await imagePdfBytes(
        widthPx: image.width,
        heightPx: image.height,
        rgba: _bytes(
          await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
        ),
        // One logical pixel is one point.
        pageWidthPt: image.width / ratio,
        pageHeightPt: image.height / ratio,
      ),
    };
  } finally {
    image.dispose();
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
