import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_moment.dart';

/// A test-only layer that records what the painter hands every layer and
/// draws one mark at longitude 90 (9 o'clock when the pointer is at 0°), the
/// asymmetry a rotationally symmetric disc lacks.
final class OrientationProbeLayer implements WheelLayer {
  final directions = <TextDirection>[];
  final points = <Offset>[];
  final zodiacs = <ZodiacColors>[];
  final bodyColors = <BodyColors>[];
  final aspectColors = <AspectColors>[];
  final glyphStyles = <TextStyle>[];
  final labelStyles = <TextStyle>[];

  @override
  void paint(WheelPaintContext context) {
    directions.add(context.textDirection);
    zodiacs.add(context.zodiac);
    bodyColors.add(context.bodyColors);
    aspectColors.add(context.aspectColors);
    glyphStyles.add(context.glyphStyle);
    labelStyles.add(context.labelStyle);
    final point = context.geometry.offsetOf(
      90,
      1,
      pointerLongitude: context.pointerLongitude,
    );
    points.add(point);
    context.canvas.drawCircle(point, 4, Paint());
  }
}

/// The wheel canvas's own [CustomPaint].
Finder wheelPaint() => find.descendant(
  of: find.byType(WheelCanvas),
  matching: find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is WheelPainter,
  ),
);

/// The wheel canvas's render object, for the `paints` matcher.
RenderBox wheelRenderObject(WidgetTester tester) =>
    tester.renderObject<RenderBox>(wheelPaint());

/// Mounts a [WheelCanvas] in a themed app, in a box of [size] (or inside
/// [wrap]'s own constraints when given).
///
/// The app registers the Zodiann and Material delegates, so `Locale('he')`
/// really resolves to RTL (without delegates the locale falls back to
/// English and the ambient direction stays LTR).
Future<void> pumpWheelCanvas(
  WidgetTester tester, {
  Size size = const Size(644, 656),
  WheelProportions proportions = WheelProportions.desktop,
  WheelState? state,
  List<WheelLayer> layers = const [
    SignRingLayer(),
    DegreeScaleLayer(),
    InnerDiscLayer(),
  ],
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.dark,
  Widget Function(Widget canvas)? wrap,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1600, 1600);
  addTearDown(tester.view.reset);
  final canvas = WheelCanvas(
    proportions: proportions,
    state: state ?? WheelState(moment: testMoment),
    layers: layers,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: ZodiannTheme.porcelain,
      darkTheme: ZodiannTheme.graphite,
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      locale: locale,
      localizationsDelegates: const [
        ZodiannLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: ZodiannLocalizations.supportedLocales,
      // The script follows the locale, exactly as the app does (ZOD-UI-002).
      builder: (context, child) => Theme(
        data: withZodiannScript(
          Theme.of(context),
          ZodiannScript.forLocale(Localizations.localeOf(context)),
        ),
        child: child!,
      ),
      home: Align(
        alignment: Alignment.topLeft,
        child: wrap != null
            ? wrap(canvas)
            : SizedBox(width: size.width, height: size.height, child: canvas),
      ),
    ),
  );
}
