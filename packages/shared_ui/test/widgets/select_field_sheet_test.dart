// ZOD-WHL-020: the "Body" select of the design's component sheet
// (design-reference/zodiann/components/components_{dark,light}.png, "Inputs
// and selectors"), rendered by ZodiannSelectField and measured by the text
// field's extractor on both sides, with the same tolerances.
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/field_features.dart';
import '../support/load_bundled_fonts.dart';
import '../support/pixels.dart';

const _boundary = Key('select-sheet-boundary');
const double _fieldWidth = 645;
const _value = 'All except the Moon';

// A row a few pixels above the box's top border on the sheet; the first row
// below it that is not the panel is the border.
const _above = {'dark': 2478, 'light': 2461};

final _themes = {
  'dark': (ZodiannTheme.graphite, graphiteTokens.surfaces),
  'light': (ZodiannTheme.porcelain, porcelainTokens.surfaces),
};

void _near(int actual, int expected, int tolerance, String reason) {
  for (final shift in [16, 8, 0]) {
    expect(
      (((actual >> shift) & 0xFF) - ((expected >> shift) & 0xFF)).abs(),
      lessThanOrEqualTo(tolerance),
      reason: '$reason: ${hex(actual)} vs ${hex(expected)}',
    );
  }
}

void _box(List<int>? got, List<int>? want, List<int> tolerance, String reason) {
  expect(got, isNotNull, reason: reason);
  expect(want, isNotNull, reason: reason);
  for (var i = 0; i < 4; i++) {
    expect(
      (got![i] - want![i]).abs(),
      lessThanOrEqualTo(tolerance[i]),
      reason: '$reason: edge $i, got $got, sheet $want',
    );
  }
}

void main() {
  setUpAll(loadBundledFonts);

  _themes.forEach((themeName, entry) {
    final (theme, s) = entry;
    testWidgets('$themeName select matches the component sheet', (
      tester,
    ) async {
      final sheet = (await tester.runAsync(
        () => decodeDesignPng('components/components_$themeName.png'),
      ))!;
      final surface = s.surface.toARGB32();
      var sheetTop = _above[themeName]!;
      while (sheet.argb(65 + 110, sheetTop) == surface) {
        sheetTop++;
      }
      FieldFeatures measure(Rgba px, int top, int scanFrom, int scanTo) =>
          measureField(
            px,
            top: top,
            scanFrom: scanFrom,
            scanTo: scanTo,
            haloWidth: 0,
            backdrop: surface,
            hasIcon: false,
            hasMessage: false,
            hasTrailingIcon: true,
            boxFill: s.bgRaised.toARGB32(),
            labelColour: s.text2.toARGB32(),
            valueColour: s.text.toARGB32(),
            iconColour: s.text3.toARGB32(),
            messageColour: s.danger.toARGB32(),
            valueRight: 400,
          );
      final want = measure(sheet, sheetTop, 42, 715);

      tester.view.physicalSize = const Size(800, 220);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: RepaintBoundary(
            key: _boundary,
            child: Material(
              color: s.surface,
              child: Padding(
                padding: const EdgeInsets.only(left: 40, top: 40),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: _fieldWidth,
                    child: ZodiannSelectField<int>(
                      label: 'Body',
                      options: const [
                        ZodiannSelectOption(value: 0, label: _value),
                      ],
                      value: 0,
                      onChanged: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final px = await Pixels.capture(
        tester,
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundary)),
      );
      final render = Rgba(px.width, px.height, px.raw);
      final top = tester
          .getTopLeft(find.byKey(ZodiannSelectField.boxKey))
          .dy
          .round();
      final got = measure(render, top, 5, 790);

      expect(want.height, 40, reason: 'sheet box height');
      expect(got.height, want.height);
      expect(got.width, want.width);
      _near(got.border, want.border, 1, 'border');
      _near(got.fill, want.fill, 1, 'fill');
      expect(want.outsideClear, isTrue);
      expect(got.outsideClear, isTrue);
      _near(got.labelInk, want.labelInk, 8, 'label ink');
      _near(got.valueInk, want.valueInk, 8, 'value ink');
      // Thin strokes never reach full coverage, as the text field's icons.
      _near(got.trailingInk, want.trailingInk, 8, 'chevron ink');
      _near(got.trailingInk, s.text3.toARGB32(), 12, 'chevron token');
      _box(got.labelBox, want.labelBox, [1, 2, 2, 3], 'label');
      _box(got.valueBox, want.valueBox, [2, 2, 2, 2], 'value');
      _box(got.trailingBox, want.trailingBox, [1, 1, 1, 1], 'chevron');
    });
  });
}
