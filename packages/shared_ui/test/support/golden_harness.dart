// ZOD-UI-015, test only: the golden harness (docs/ui-goldens.md). A
// `GoldenSpec` is one component and its cases; every case is rendered in the
// four combinations dark/light × EN/HE and compared with a committed PNG
// through `ZodiannGoldenComparator`.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'golden_comparator.dart';
import 'golden_copy.dart';
import 'load_bundled_fonts.dart';

export 'golden_copy.dart' show GoldenCopy;

/// The four combinations. `name` is the file-name part (`dark-en`).
enum GoldenCombo {
  darkEn(dark: true, hebrew: false),
  darkHe(dark: true, hebrew: true),
  lightEn(dark: false, hebrew: false),
  lightHe(dark: false, hebrew: true);

  const GoldenCombo({required this.dark, required this.hebrew});

  final bool dark;
  final bool hebrew;

  String get name => '${dark ? 'dark' : 'light'}-${hebrew ? 'he' : 'en'}';

  /// Graphite (dark) or Porcelain (light), with the Hebrew type script in
  /// Hebrew.
  ThemeData get theme {
    final base = dark ? ZodiannTheme.graphite : ZodiannTheme.porcelain;
    return hebrew ? withZodiannScript(base, ZodiannScript.hebrew) : base;
  }
}

typedef GoldenBuilder = Widget Function(GoldenCombo combo, GoldenCopy copy);

/// One picture of a component: a `states` sheet or a `focus` case.
class GoldenCase {
  GoldenCase({
    required this.id,
    required this.build,
    this.size = const Size(360, 200),
    this.focusFirst = false,
    this.languageNeutral = false,
    this.pump = const Duration(milliseconds: 400),
  });

  /// The file-name part: `states`, `focus`.
  final String id;
  final GoldenBuilder build;

  /// The cell, in logical pixels (device pixel ratio 1).
  final Size size;

  /// Gives the first focusable control keyboard focus before the capture.
  final bool focusFirst;

  /// The picture is the same in English and Hebrew (a logo, an icon grid).
  final bool languageNeutral;

  /// How long the frames run before the capture (a fixed, deterministic
  /// duration; never `pumpAndSettle`).
  final Duration pump;
}

/// A component and its cases.
class GoldenSpec {
  GoldenSpec({
    required this.component,
    required this.covers,
    required this.cases,
  });

  /// The image folder and the test-name prefix, for example `ZodiannBanner`.
  final String component;

  /// The public widget classes the cases must build (no generic suffix).
  final List<String> covers;
  final List<GoldenCase> cases;
}

/// The tests a spec defines and whether they are skipped.
typedef GoldenPlan = ({List<String> testNames, String? skipReason});

/// Decides what [defineGoldenSpec] registers. Off Windows the goldens skip
/// with a reason, except when the `CI` variable is set: there it throws, so a
/// runner change cannot silently skip them.
GoldenPlan goldenPlan(
  GoldenSpec spec, {
  bool? isWindows,
  Map<String, String>? environment,
}) {
  final windows = isWindows ?? Platform.isWindows;
  final env = environment ?? Platform.environment;
  String? skipReason;
  if (!windows) {
    if ((env['CI'] ?? '').isNotEmpty) {
      throw StateError(
        'Golden tests run on Windows only, and this CI host is not Windows: '
        'refusing to skip them silently (docs/ui-goldens.md).',
      );
    }
    skipReason =
        'golden tests run on Windows only (docs/ui-goldens.md); skipped here';
  }
  return (
    testNames: [
      for (final c in spec.cases)
        for (final combo in GoldenCombo.values)
          '${spec.component} ${c.id} ${combo.name}',
    ],
    skipReason: skipReason,
  );
}

final _cellKey = GlobalKey(debugLabel: 'golden cell');
final _caseKey = GlobalKey(debugLabel: 'golden case');

/// Renders [c] of [spec] in [combo] and returns the cell's image. Expects the
/// bundled fonts to be loaded (`setUpAll(loadBundledFonts)`).
Future<ui.Image> renderGoldenImage(
  WidgetTester tester,
  GoldenSpec spec,
  GoldenCase c,
  GoldenCombo combo,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = c.size;
  addTearDown(tester.view.reset);
  // A fresh tree each time: a route pushed by an earlier render must not stay.
  await tester.pumpWidget(const SizedBox.shrink());

  final theme = combo.theme;
  final bg = theme.extension<ZodiannSurfaces>()!.bg;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, navigator) => Directionality(
        textDirection: combo.hebrew ? TextDirection.rtl : TextDirection.ltr,
        child: RepaintBoundary(
          key: _cellKey,
          child: ColoredBox(color: bg, child: navigator),
        ),
      ),
      home: Material(
        type: MaterialType.transparency,
        child: SizedBox.fromSize(
          size: c.size,
          child: Center(
            key: _caseKey,
            child: c.build(combo, GoldenCopy(hebrew: combo.hebrew)),
          ),
        ),
      ),
    ),
  );
  if (c.focusFirst) {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    // A control that autofocuses already holds focus after the first frame;
    // moving on would ring a different control than the real screen does.
    await tester.pump();
    final caseElement = tester.element(find.byKey(_caseKey));
    if (!_focusIsInside(caseElement)) {
      FocusScope.of(caseElement).nextFocus();
      await tester.pump();
    }
    if (!_focusIsInside(caseElement)) {
      throw StateError(
        '${spec.component} ${c.id}: the case asks for focus but nothing in it '
        'took focus (every control disabled?), so the golden would show no '
        'focus ring.',
      );
    }
  }
  // An asset image decodes in real time, not in the test's fake time: decode
  // them first, or the picture is blank.
  for (final element in find.byType(Image).evaluate()) {
    await tester.runAsync(
      () => precacheImage((element.widget as Image).image, element),
    );
  }
  await tester.pump(c.pump);

  final error = tester.takeException();
  if (error != null) throw error as Object;
  for (final name in spec.covers) {
    final built = find
        .byWidgetPredicate(
          (w) => w.runtimeType.toString().split('<').first == name,
        )
        .evaluate();
    if (built.isEmpty) {
      throw StateError(
        'Spec ${spec.component} covers $name, but its case "${c.id}" '
        'builds none.',
      );
    }
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_cellKey),
  );
  return (await tester.runAsync(boundary.toImage))!;
}

/// The PNG bytes of [renderGoldenImage].
Future<Uint8List> renderGoldenBytes(
  WidgetTester tester,
  GoldenSpec spec,
  GoldenCase c,
  GoldenCombo combo,
) async {
  final image = await renderGoldenImage(tester, spec, c, combo);
  final data = await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.png),
  );
  return data!.buffer.asUint8List();
}

/// Registers one test per case and combination, each comparing with
/// `images/<Component>/<case>.<combo>.png` (the runner's folder).
void defineGoldenSpec(
  GoldenSpec spec, {
  bool? isWindows,
  Map<String, String>? environment,
}) {
  final plan = goldenPlan(spec, isWindows: isWindows, environment: environment);
  final skipReason = plan.skipReason;
  if (skipReason != null) debugPrint('${spec.component}: $skipReason');

  group(spec.component, () {
    late GoldenFileComparator previous;
    setUpAll(() async {
      await loadBundledFonts();
      previous = goldenFileComparator;
      goldenFileComparator = ZodiannGoldenComparator(
        Uri.file(
          '${Directory.current.path}/test/goldens/component_goldens_test.dart',
        ),
      );
    });
    tearDownAll(() => goldenFileComparator = previous);

    for (final c in spec.cases) {
      for (final combo in GoldenCombo.values) {
        testWidgets('${c.id} ${combo.name}', skip: skipReason != null, (
          tester,
        ) async {
          final image = await renderGoldenImage(tester, spec, c, combo);
          await expectLater(
            image,
            matchesGoldenFile(
              'images/${spec.component}/${c.id}.${combo.name}.png',
            ),
          );
        });
      }
    }
  });
}

/// Whether the primary focus is a descendant of [caseElement].
bool _focusIsInside(Element caseElement) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var inside = false;
  context.visitAncestorElements((ancestor) {
    if (ancestor == caseElement) inside = true;
    return !inside;
  });
  return inside;
}
