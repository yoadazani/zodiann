// ZOD-UI-005: ZodiannTextField behaviour: typing, the four states (border,
// outside halo, error message, disabled), the label tap, the leading icon and
// placeholder, invalid-input handling (NFR-R2), text-entry settings, text
// scale, RTL and the L-7 left-to-right value, semantics, lifecycle, themes.
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_text_field.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

const _message =
    'Enter a number from 9 to 3,721. The largest square is 61 × 61.';

Widget _field({
  String label = 'Anchor',
  TextEditingController? controller,
  FocusNode? focusNode,
  ZodiannIconData? leadingIcon,
  String? hintText,
  String? errorText,
  bool enabled = true,
  bool ltr = false,
  TextInputType? keyboardType,
  TextInputAction? textInputAction,
  List<TextInputFormatter>? inputFormatters,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  double width = 320,
  VoidCallback? onLeadingIconTap,
  String? leadingIconSemanticLabel,
  bool inline = false,
}) => SizedBox(
  width: width,
  child: ZodiannTextField(
    label: label,
    controller: controller,
    focusNode: focusNode,
    leadingIcon: leadingIcon,
    onLeadingIconTap: onLeadingIconTap,
    leadingIconSemanticLabel: leadingIconSemanticLabel,
    hintText: hintText,
    errorText: errorText,
    enabled: enabled,
    ltr: ltr,
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    inputFormatters: inputFormatters,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    inline: inline,
  ),
);

Finder get _box => find.byKey(ZodiannTextField.inputBoxKey);
Finder get _editable => find.byType(EditableText);
Finder _icon(ZodiannIconData d) =>
    find.byWidgetPredicate((w) => w is ZodiannIcon && w.icon == d);
Finder get _halo => find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is ZodiannFieldHaloPainter,
);

ZodiannSurfaces _s(ThemeData t) => t.extension<ZodiannSurfaces>()!;
Color _border(WidgetTester tester) {
  final d = tester.widget<DecoratedBox>(_box).decoration as BoxDecoration;
  return (d.border! as Border).top.color;
}

Color? _haloColor(WidgetTester tester) {
  final f = _halo;
  if (f.evaluate().isEmpty) return null;
  return (tester.widget<CustomPaint>(f).painter! as ZodiannFieldHaloPainter)
      .color;
}

Iterable<SemanticsNode> _textFieldNodes(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    // A node merged up into its parent is the same logical node.
    if (!n.isMergedIntoParent &&
        n.getSemanticsData().flagsCollection.isTextField) {
      out.add(n);
    }
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  // The root pipeline owner has no semantics owner in Flutter 3.50 under test;
  // the deprecated accessor is the one that does.
  // ignore: deprecated_member_use
  walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  return out;
}

void main() {
  setUpAll(loadBundledFonts);
  final graphite = ZodiannTheme.graphite;
  final porcelain = ZodiannTheme.porcelain;

  testWidgets('1. typing reports the text and the controller holds it', (
    tester,
  ) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    final seen = <String>[];
    await pumpInApp(tester, _field(controller: c, onChanged: seen.add));
    await tester.enterText(_editable, '15/04/2026');
    expect(seen, ['15/04/2026']);
    expect(c.text, '15/04/2026');
  });

  testWidgets(
    '2. default: line border, no halo, 40 high, 12/500 text-2 label',
    (tester) async {
      await pumpInApp(tester, _field());
      final s = _s(graphite);
      expect(_border(tester), s.line);
      expect(_halo, findsNothing);
      expect(tester.getSize(_box).height, 40);
      final label = tester.widget<Text>(find.text('Anchor'));
      expect(label.style!.fontSize, 12);
      expect(label.style!.fontWeight, FontWeight.w500);
      expect(label.style!.color, s.text2);
      expect(
        tester.getBottomLeft(find.text('Anchor')).dy,
        lessThanOrEqualTo(tester.getTopLeft(_box).dy),
        reason: 'the label is above the field',
      );
      expect(
        tester.getTopLeft(_box).dy -
            tester.getBottomLeft(find.text('Anchor')).dy,
        lessThanOrEqualTo(ZodiannSize.fieldGap + 6),
      );
      expect(
        tester.widget<DecoratedBox>(_box).decoration,
        isA<BoxDecoration>(),
      );
      final d = tester.widget<DecoratedBox>(_box).decoration as BoxDecoration;
      expect(d.color, s.bgRaised);
      expect(d.borderRadius, ZodiannRadius.control);
    },
  );

  testWidgets('3. focus: accent border and a 3 px accent-soft halo outside', (
    tester,
  ) async {
    await pumpInApp(tester, _field());
    final s = _s(graphite);
    final before = tester.getSize(find.byType(ZodiannTextField));
    await tester.tap(_editable);
    await tester.pump();
    expect(_border(tester), s.accent);
    expect(_haloColor(tester), s.accentSoft);
    final p =
        tester.widget<CustomPaint>(_halo).painter! as ZodiannFieldHaloPainter;
    expect(p.width, ZodiannSize.fieldHalo);
    expect(p.radius, ZodiannRadius.control.topLeft.x);
    expect(
      tester.getSize(find.byType(ZodiannTextField)),
      before,
      reason: 'the halo takes no layout',
    );
  });

  testWidgets('4. error: danger border, danger-soft halo, message with icon', (
    tester,
  ) async {
    await pumpInApp(tester, _field(errorText: _message));
    final s = _s(graphite);
    expect(_border(tester), s.danger);
    expect(_haloColor(tester), s.dangerSoft);
    expect(find.text(_message), findsOneWidget);
    expect(_icon(ZodiannIcons.alert), findsOneWidget);
    final t = tester.widget<Text>(find.text(_message));
    expect(t.style!.color, s.danger);
    expect(t.style!.fontSize, 12);
    // Error wins over focus.
    await tester.tap(_editable);
    await tester.pump();
    expect(_border(tester), s.danger);
    expect(_haloColor(tester), s.dangerSoft);
    // The halo and the message take no layout beyond the message row.
    final noError = tester.getSize(_box);
    expect(noError.height, 40);
  });

  testWidgets('4b. an error halo does not change the field size', (
    tester,
  ) async {
    await pumpInApp(tester, _field());
    final plain =
        tester.getTopLeft(_box) -
        tester.getTopLeft(find.byType(ZodiannTextField));
    await pumpInApp(tester, _field(errorText: _message));
    expect(
      tester.getTopLeft(_box) -
          tester.getTopLeft(find.byType(ZodiannTextField)),
      plain,
      reason: 'the message goes below; the halo takes no layout',
    );
    expect(tester.getSize(_box).height, 40);
  });

  testWidgets('5. empty or blank errorText asserts; disabled ignores it', (
    tester,
  ) async {
    expect(
      () => ZodiannTextField(label: 'x', errorText: ''),
      throwsAssertionError,
    );
    expect(
      () => ZodiannTextField(label: 'x', errorText: '  '),
      throwsAssertionError,
    );
    await pumpInApp(tester, _field(errorText: _message, enabled: false));
    final s = _s(graphite);
    expect(_border(tester), s.line);
    expect(_halo, findsNothing);
    expect(find.text(_message), findsNothing);
    expect(_icon(ZodiannIcons.alert), findsNothing);
  });

  testWidgets('6. disabled: 45 % box, full-strength label, inert', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final seen = <String>[];
    await pumpInApp(
      tester,
      _field(enabled: false, focusNode: node, onChanged: seen.add),
    );
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: _box, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, ZodiannStates.fieldDisabledOpacity);
    expect(
      find.ancestor(of: find.text('Anchor'), matching: find.byType(Opacity)),
      findsNothing,
    );
    await tester.tap(_editable, warnIfMissed: false);
    await tester.pump();
    expect(node.hasFocus, isFalse);
    // Programmatic focus is refused too (the field is out of the focus tree).
    node.requestFocus();
    await tester.pump();
    expect(node.hasFocus, isFalse);
    expect(_halo, findsNothing);
    final editable = tester.widget<EditableText>(_editable);
    expect(editable.readOnly, isTrue);
    expect(seen, isEmpty);
  });

  testWidgets('7. the label focuses the field; the hit area is 44 or more', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await pumpInApp(tester, _field(focusNode: node));
    await tester.tap(find.text('Anchor'));
    await tester.pump();
    expect(node.hasFocus, isTrue);
    node.unfocus();
    await tester.pump();
    // The 6 px gap between label and input counts as inside the label area.
    final labelBottom = tester.getBottomLeft(find.text('Anchor')).dy;
    final boxTop = tester.getTopLeft(_box).dy;
    expect(boxTop - labelBottom, greaterThan(0));
    await tester.tapAt(
      Offset(tester.getTopLeft(_box).dx + 20, (labelBottom + boxTop) / 2),
    );
    await tester.pump();
    expect(node.hasFocus, isTrue);
    node.unfocus();
    await tester.pump();
    // Outside the column nothing focuses.
    await tester.tapAt(const Offset(2, 2));
    await tester.pump();
    expect(node.hasFocus, isFalse);
    // The tappable region (label plus input) is at least 44 px high.
    final region =
        tester.getBottomLeft(_box).dy -
        tester.getTopLeft(find.text('Anchor')).dy;
    expect(region, greaterThanOrEqualTo(ZodiannSize.minTouchTarget));
  });

  testWidgets('8. placeholder only while empty; leading icon 16 px text-3', (
    tester,
  ) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    await pumpInApp(
      tester,
      _field(
        controller: c,
        hintText: 'dd/mm/yyyy',
        leadingIcon: ZodiannIcons.calendar,
      ),
    );
    final s = _s(graphite);
    expect(find.text('dd/mm/yyyy'), findsOneWidget);
    expect(tester.widget<Text>(find.text('dd/mm/yyyy')).style!.color, s.text3);
    final icon = tester.widget<ZodiannIcon>(_icon(ZodiannIcons.calendar));
    expect(icon.size, ZodiannSize.iconSmall);
    expect(icon.color, s.text3);
    await tester.enterText(_editable, '1');
    await tester.pump();
    expect(find.text('dd/mm/yyyy'), findsNothing);
    await pumpInApp(tester, _field());
    expect(find.byType(ZodiannIcon), findsNothing);
  });

  group('9. invalid input never crashes (NFR-R2)', () {
    // A lone surrogate cannot be written as a Dart literal (the front end turns
    // it into U+FFFD), so it is built from its code unit.
    String lone(int unit) => String.fromCharCode(unit);
    final fuzz = <String>[
      '',
      'abc',
      'x' * 10000,
      '‏‎15/04‏',
      '😀📅',
      '\u0000',
      'line one\nline two',
      lone(0xD800),
    ];
    testWidgets('a parser harness turns text in a date field into an error', (
      tester,
    ) async {
      final c = TextEditingController();
      addTearDown(c.dispose);
      String? error;
      late StateSetter set;
      await pumpInApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _field(
              controller: c,
              errorText: error,
              onChanged: (v) => set(
                () => error =
                    RegExp(r'^\d{2}/\d{2}/\d{4}$').hasMatch(v) || v.isEmpty
                    ? null
                    : 'Enter a date like 15/04/2026.',
              ),
            );
          },
        ),
      );
      await tester.enterText(_editable, 'abc');
      await tester.pump();
      expect(find.text('Enter a date like 15/04/2026.'), findsOneWidget);
      expect(_border(tester), _s(graphite).danger);
      await tester.enterText(_editable, '15/04/2026');
      await tester.pump();
      expect(find.text('Enter a date like 15/04/2026.'), findsNothing);
      expect(_border(tester), isNot(_s(graphite).danger));
    });
    for (final input in fuzz) {
      testWidgets('accepts ${input.length}-char input without an exception', (
        tester,
      ) async {
        await pumpInApp(tester, _field(errorText: 'bad', ltr: true));
        await tester.enterText(_editable, input);
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('10. entry settings reach the EditableText', (tester) async {
    final calls = <String>[];
    final fmt = FilteringTextInputFormatter.digitsOnly;
    await pumpInApp(
      tester,
      _field(
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [fmt],
        onSubmitted: calls.add,
      ),
    );
    final e = tester.widget<EditableText>(_editable);
    final s = _s(graphite);
    expect(e.keyboardType, TextInputType.number);
    expect(e.textInputAction, TextInputAction.done);
    expect(e.inputFormatters, contains(fmt));
    expect(e.autocorrect, isFalse);
    expect(e.enableSuggestions, isFalse);
    expect(e.maxLines, 1);
    expect(e.cursorColor, s.accent);
    expect(e.selectionColor, s.accentLine);
    expect(e.scrollPadding, isNot(EdgeInsets.zero));
    await tester.enterText(_editable, '12ab3');
    expect(tester.widget<EditableText>(_editable).controller.text, '123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(calls, ['123']);
  });

  testWidgets('10b. a long ltr value in an RTL layout scrolls, no overflow', (
    tester,
  ) async {
    await pumpInApp(tester, _field(ltr: true, width: 160), hebrew: true);
    await tester.enterText(_editable, '0123456789' * 20);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('11. text scale 2.0: the field grows, the message wraps', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: MaterialApp(
          theme: graphite,
          home: Material(
            child: Center(child: _field(errorText: _message, width: 300)),
          ),
        ),
      ),
    );
    expect(tester.getSize(_box).height, greaterThan(40));
    expect(tester.takeException(), isNull);
    final msg = tester.getSize(find.text(_message));
    expect(msg.height, greaterThan(2 * 12 * 1.45), reason: 'wrapped');
    expect(msg.width, lessThanOrEqualTo(300));
  });

  testWidgets('12. RTL mirrors; ltr keeps the value left-to-right', (
    tester,
  ) async {
    final c = TextEditingController(text: '15/04/2026');
    addTearDown(c.dispose);
    await pumpInApp(
      tester,
      _field(controller: c, leadingIcon: ZodiannIcons.calendar, ltr: true),
      hebrew: true,
    );
    final box = tester.getRect(_box);
    final icon = tester.getRect(_icon(ZodiannIcons.calendar));
    expect(
      icon.right,
      greaterThan(box.center.dx),
      reason: 'the icon sits at the start (right in RTL)',
    );
    final e = tester.widget<EditableText>(_editable);
    expect(e.textDirection, TextDirection.ltr);
    expect(e.textAlign, TextAlign.start);
    expect(
      tester.getRect(_editable).left,
      lessThan(icon.left),
      reason: 'the editable fills the row beside the icon',
    );
    final style = e.style;
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(style.color, _s(graphite).text);
    expect(style.fontSize, 14);
    // Without ltr the value follows the app direction.
    await pumpInApp(tester, _field(controller: c), hebrew: true);
    expect(tester.widget<EditableText>(_editable).textDirection, isNull);
    await pumpInApp(tester, _field(controller: c), hebrew: false);
    expect(
      tester.widget<EditableText>(_editable).style.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  testWidgets('12b. Hebrew: a hint starts at the right edge; with ltr it is '
      'pinned at the left (L-5, L-7)', (tester) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    await pumpInApp(
      tester,
      _field(controller: c, hintText: 'dd/mm/yyyy'),
      hebrew: true,
    );
    final box = tester.getRect(_box);
    expect(
      tester.getRect(find.text('dd/mm/yyyy')).center.dx,
      greaterThan(box.center.dx),
    );
    await pumpInApp(
      tester,
      _field(controller: c, hintText: 'dd/mm/yyyy', ltr: true),
      hebrew: true,
    );
    expect(
      tester.getRect(find.text('dd/mm/yyyy')).center.dx,
      lessThan(box.center.dx),
    );
  });

  testWidgets('13. semantics: one text-field node with label, hint, value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = TextEditingController(text: '4,000');
    addTearDown(c.dispose);
    await pumpInApp(
      tester,
      _field(
        controller: c,
        hintText: 'cells',
        errorText: _message,
        leadingIcon: ZodiannIcons.calendar,
      ),
    );
    final nodes = _textFieldNodes(tester).toList();
    expect(nodes, hasLength(1));
    final data = nodes.single.getSemanticsData();
    expect(data.label, contains('Anchor'));
    expect(data.hint, contains('cells'));
    expect(data.hint, contains(_message));
    expect(data.value, '4,000');
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    expect(
      find.bySemanticsLabel('Anchor'),
      findsOneWidget,
      reason: 'the visible label text is excluded, not a second node',
    );
    // The message row is a live region.
    final live = tester.getSemantics(find.text(_message));
    expect(live.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
    await pumpInApp(tester, _field(controller: c, enabled: false));
    final off = _textFieldNodes(tester).single.getSemanticsData();
    expect(off.flagsCollection.isEnabled, Tristate.isFalse);
    expect(off.hint, isNot(contains(_message)));
    handle.dispose();
  });

  group('14. lifecycle', () {
    testWidgets('an owned controller and node live and die with the widget', (
      tester,
    ) async {
      await pumpInApp(tester, _field());
      await tester.enterText(_editable, 'kept');
      final e = tester.widget<EditableText>(_editable);
      final c = e.controller;
      final n = e.focusNode;
      await tester.pumpWidget(const SizedBox());
      expect(
        () => c.addListener(() {}),
        throwsFlutterError,
        reason: 'the owned controller was disposed',
      );
      expect(() => n.addListener(() {}), throwsFlutterError);
    });

    testWidgets('a supplied controller and node are never disposed', (
      tester,
    ) async {
      final c = TextEditingController(text: 'mine');
      final n = FocusNode();
      await pumpInApp(tester, _field(controller: c, focusNode: n));
      await tester.pumpWidget(const SizedBox());
      c.addListener(() {});
      n.addListener(() {});
      c.dispose();
      n.dispose();
    });

    testWidgets('swapping controller, node and enabled keeps working', (
      tester,
    ) async {
      final c1 = TextEditingController(text: 'one');
      final c2 = TextEditingController(text: 'two');
      final n1 = FocusNode();
      final n2 = FocusNode();
      addTearDown(() {
        c1.dispose();
        c2.dispose();
        n1.dispose();
        n2.dispose();
      });
      await pumpInApp(tester, _field(controller: c1, focusNode: n1));
      await tester.tap(_editable);
      await tester.pump();
      expect(n1.hasFocus, isTrue);
      await pumpInApp(tester, _field(controller: c2, focusNode: n2));
      expect(tester.widget<EditableText>(_editable).controller, c2);
      expect(tester.widget<EditableText>(_editable).focusNode, n2);
      await tester.tap(_editable);
      await tester.pump();
      expect(_border(tester), _s(graphite).accent, reason: 'follows n2');
      await pumpInApp(
        tester,
        _field(controller: c2, focusNode: n2, enabled: false),
      );
      await tester.pump();
      expect(n2.hasFocus, isFalse, reason: 'disabling drops focus');
      expect(c2.text, 'two');
      expect(_border(tester), _s(graphite).line);
    });
  });

  testWidgets(
    '16. inputWidth narrows the box; label and message keep the width',
    (tester) async {
      await pumpInApp(
        tester,
        SizedBox(
          width: 400,
          child: ZodiannTextField(
            label: 'Cells, disabled until Custom is chosen',
            errorText: _message,
            inputWidth: 120,
          ),
        ),
      );
      expect(tester.getSize(_box).width, 120);
      expect(
        tester
            .getSize(find.text('Cells, disabled until Custom is chosen'))
            .height,
        lessThan(2 * 12 * 1.45),
        reason: 'the label is on one line',
      );
      expect(tester.getSize(find.text(_message)).width, greaterThan(200));
      // The box sits at the start edge, also in a Hebrew layout.
      await pumpInApp(
        tester,
        SizedBox(
          width: 400,
          child: ZodiannTextField(label: 'x', inputWidth: 120),
        ),
        hebrew: true,
      );
      expect(
        tester.getRect(_box).right,
        closeTo(tester.getRect(find.byType(ZodiannTextField)).right, 0.5),
      );
    },
  );

  group('17. selection handles on every platform (review I1)', () {
    for (final entry in {
      TargetPlatform.android: materialTextSelectionHandleControls,
      TargetPlatform.fuchsia: materialTextSelectionHandleControls,
      TargetPlatform.iOS: materialTextSelectionHandleControls,
      TargetPlatform.macOS: desktopTextSelectionHandleControls,
      TargetPlatform.linux: desktopTextSelectionHandleControls,
      TargetPlatform.windows: desktopTextSelectionHandleControls,
    }.entries) {
      testWidgets('${entry.key.name} uses controls that draw handles', (
        tester,
      ) async {
        await pumpInApp(
          tester,
          _field(),
          theme: graphite.copyWith(platform: entry.key),
        );
        expect(
          tester.widget<EditableText>(_editable).selectionControls,
          same(entry.value),
        );
      });
    }
  });

  group('18. the whole 40 px box takes taps (review I2)', () {
    for (final spot in <(String, Offset Function(WidgetTester))>[
      ('near the top edge', (t) => t.getTopLeft(_box) + const Offset(150, 3)),
      (
        'near the bottom edge',
        (t) => t.getBottomLeft(_box) + const Offset(150, -4),
      ),
      (
        'in the left padding',
        (t) => t.getRect(_box).centerLeft + const Offset(4, 0),
      ),
      ('on the leading icon', (t) => t.getCenter(_icon(ZodiannIcons.calendar))),
      (
        'in the right padding',
        (t) => t.getRect(_box).centerRight - const Offset(4, 0),
      ),
    ]) {
      testWidgets('a tap ${spot.$1} focuses the field', (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await pumpInApp(
          tester,
          _field(focusNode: node, leadingIcon: ZodiannIcons.calendar),
        );
        expect(node.hasFocus, isFalse);
        await tester.tapAt(spot.$2(tester));
        await tester.pump();
        expect(node.hasFocus, isTrue);
      });
    }
  });

  testWidgets('19. the error message is its own live-region node (review M2)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget host(String message) => Semantics(
      container: true,
      label: 'host',
      child: _field(errorText: message),
    );
    await pumpInApp(tester, host('First problem'));
    var node = tester.getSemantics(find.text('First problem'));
    var data = node.getSemanticsData();
    expect(data.label, 'First problem');
    expect(data.flagsCollection.isLiveRegion, isTrue);
    await pumpInApp(tester, host('Second problem'));
    node = tester.getSemantics(find.text('Second problem'));
    data = node.getSemanticsData();
    expect(data.label, 'Second problem');
    expect(data.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  group('20. well-formed text (review M1)', () {
    String lone(int unit) => String.fromCharCode(unit);
    testWidgets('unpaired surrogates are removed, pairs are kept', (
      tester,
    ) async {
      await pumpInApp(tester, _field());
      for (final (input, want) in [
        ('a${lone(0xD800)}b', 'ab'),
        ('${lone(0xDC00)}x', 'x'),
        ('${lone(0xD800)}A', 'A'),
        ('😀', '😀'),
        ('a😀b', 'a😀b'),
      ]) {
        await tester.enterText(_editable, input);
        await tester.pump();
        expect(
          tester.widget<EditableText>(_editable).controller.text,
          want,
          reason: input.codeUnits.toString(),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a caller formatter that splits a pair cannot leave half', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        _field(
          inputFormatters: [
            TextInputFormatter.withFunction(
              (o, n) => n.copyWith(text: n.text.substring(0, 1)),
            ),
          ],
        ),
      );
      await tester.enterText(_editable, '😀');
      await tester.pump();
      expect(tester.widget<EditableText>(_editable).controller.text, '');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('15. both themes read their own surfaces', (tester) async {
    for (final theme in [graphite, porcelain]) {
      await pumpInApp(tester, _field(errorText: _message), theme: theme);
      await tester.pumpAndSettle();
      final s = _s(theme);
      expect(_border(tester), s.danger);
      expect(_haloColor(tester), s.dangerSoft);
      final d = tester.widget<DecoratedBox>(_box).decoration as BoxDecoration;
      expect(d.color, s.bgRaised);
      await pumpInApp(tester, _field(), theme: theme);
      await tester.pumpAndSettle();
      expect(_border(tester), s.line);
      expect(tester.widget<Text>(find.text('Anchor')).style!.color, s.text2);
    }
  });
  group('the tappable leading icon (ZOD-WHL-014)', () {
    Widget tappable({
      required VoidCallback onTap,
      FocusNode? node,
      bool enabled = true,
      TextDirection? direction,
    }) {
      final field = _field(
        focusNode: node,
        leadingIcon: ZodiannIcons.calendar,
        onLeadingIconTap: onTap,
        leadingIconSemanticLabel: 'Open calendar',
        enabled: enabled,
      );
      return direction == null
          ? field
          : Directionality(textDirection: direction, child: field);
    }

    testWidgets('a tap on the icon calls the handler, not the field', (
      tester,
    ) async {
      var taps = 0;
      final node = FocusNode();
      addTearDown(node.dispose);
      await pumpInApp(tester, tappable(onTap: () => taps++, node: node));
      await tester.tap(_icon(ZodiannIcons.calendar));
      await tester.pump();
      expect(taps, 1);
      expect(node.hasFocus, isFalse);
    });

    testWidgets('a tap elsewhere in the box still focuses the field', (
      tester,
    ) async {
      var taps = 0;
      final node = FocusNode();
      addTearDown(node.dispose);
      await pumpInApp(tester, tappable(onTap: () => taps++, node: node));
      await tester.tapAt(
        tester.getRect(_box).centerRight - const Offset(40, 0),
      );
      await tester.pump();
      expect(taps, 0);
      expect(node.hasFocus, isTrue);
    });

    testWidgets('a screen reader gets the action on the field, and the label '
        'stays the field label', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpInApp(tester, tappable(onTap: () {}));
      final data = tester
          .getSemantics(find.bySemanticsLabel('Anchor'))
          .getSemanticsData();
      expect(data.label, 'Anchor');
      final labels = [
        for (final id in data.customSemanticsActionIds!)
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(labels, ['Open calendar']);
      handle.dispose();
    });

    testWidgets('the custom action calls the handler', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await pumpInApp(tester, tappable(onTap: () => taps++));
      final node = tester.getSemantics(find.bySemanticsLabel('Anchor'));
      final id = node.getSemanticsData().customSemanticsActionIds!.single;
      tester.semantics.performAction(
        find.semantics.byLabel('Anchor'),
        SemanticsAction.customAction,
        args: id,
      );
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('the hit area is the box height and 44 wide from the edge, '
        'and the box stays 40 px', (tester) async {
      await pumpInApp(tester, tappable(onTap: () {}));
      expect(tester.getSize(_box).height, ZodiannSize.control);
      final area = tester.getRect(find.byType(ZodiannPressable));
      expect(area.height, ZodiannSize.control);
      expect(area.width, ZodiannSize.minTouchTarget);
      expect(area.left, tester.getRect(_box).left);
    });

    testWidgets('the icon is drawn where it is without a handler; the value '
        'moves 8 px', (tester) async {
      await pumpInApp(tester, _field(leadingIcon: ZodiannIcons.calendar));
      final plain = tester.getRect(_icon(ZodiannIcons.calendar));
      final plainText = tester.getTopLeft(_editable);
      await pumpInApp(tester, tappable(onTap: () {}));
      expect(tester.getRect(_icon(ZodiannIcons.calendar)), plain);
      expect(
        tester.getTopLeft(_editable).dx - plainText.dx,
        ZodiannSize.minTouchTarget - 36,
        reason: 'the value starts 8 px further along',
      );
    });

    testWidgets('a disabled field ignores the tap', (tester) async {
      var taps = 0;
      await pumpInApp(tester, tappable(onTap: () => taps++, enabled: false));
      await tester.tap(_icon(ZodiannIcons.calendar), warnIfMissed: false);
      await tester.pump();
      expect(taps, 0);
    });

    testWidgets('a handler without a label asserts', (tester) async {
      expect(
        () => ZodiannTextField(
          label: 'x',
          leadingIcon: ZodiannIcons.calendar,
          onLeadingIconTap: () {},
        ),
        throwsAssertionError,
      );
    });

    testWidgets('without a handler the icon stays excluded and untappable', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpInApp(tester, _field(leadingIcon: ZodiannIcons.calendar));
      expect(find.byType(ZodiannPressable), findsNothing);
      final data = tester
          .getSemantics(find.bySemanticsLabel('Anchor'))
          .getSemanticsData();
      expect(data.customSemanticsActionIds ?? const <int>[], isEmpty);
      handle.dispose();
    });

    testWidgets('right to left: the icon sits at the start edge, right', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        tappable(onTap: () {}, direction: TextDirection.rtl),
      );
      expect(
        tester.getCenter(_icon(ZodiannIcons.calendar)).dx,
        greaterThan(tester.getCenter(_box).dx),
      );
    });
  });

  group('a control beside the box, error under the box only (ZOD-NFR-017)', () {
    const button = ValueKey('trailing');
    Widget field({String? errorText, bool only = true}) => SizedBox(
      width: 400,
      child: ZodiannTextField(
        label: 'Anchor',
        errorText: errorText,
        errorUnderInputOnly: only,
        trailing: ZodiannButton(key: button, label: 'Today', onPressed: () {}),
      ),
    );

    testWidgets('the control stays level with the box when a message '
        'appears', (tester) async {
      await pumpInApp(tester, field());
      final box = tester.getRect(_box);
      final control = tester.getRect(find.byKey(button));
      expect((box.center.dy - control.center.dy).abs(), lessThan(0.5));

      await pumpInApp(tester, field(errorText: _message));
      final boxWith = tester.getRect(_box);
      final controlWith = tester.getRect(find.byKey(button));
      expect(boxWith.height, box.height);
      expect(controlWith.size, control.size);
      expect((boxWith.center.dy - controlWith.center.dy).abs(), lessThan(0.5));
    });

    testWidgets('the message is under the box, within its width, clear of '
        'the control', (tester) async {
      await pumpInApp(tester, field(errorText: _message));
      final box = tester.getRect(_box);
      final control = tester.getRect(find.byKey(button));
      final message = tester.getRect(find.text(_message));
      expect(message.top, greaterThanOrEqualTo(box.bottom));
      expect(message.right, lessThanOrEqualTo(box.right + 0.5));
      expect(message.overlaps(control), isFalse);
    });

    testWidgets('off by default: the message spans under both', (tester) async {
      await pumpInApp(tester, field(errorText: _message, only: false));
      final control = tester.getRect(find.byKey(button));
      expect(
        tester.getRect(find.text(_message)).right,
        greaterThan(control.left),
      );
    });
  });

  group('20. a control beside the box (ZOD-SQR-020)', () {
    const button = ValueKey('trailing');

    Widget beside({
      String? errorText,
      double? inputWidth,
      bool trailing = true,
      FocusNode? focusNode,
      TextEditingController? controller,
      VoidCallback? onPressed,
      double width = 400,
    }) => SizedBox(
      width: width,
      child: ZodiannTextField(
        label: 'Anchor',
        hintText: 'cells',
        errorText: errorText,
        inputWidth: inputWidth,
        focusNode: focusNode,
        controller: controller,
        trailing: trailing
            ? ZodiannButton(
                key: button,
                label: 'Today',
                onPressed: onPressed ?? () {},
              )
            : null,
      ),
    );

    testWidgets('its centre is the box centre, with and without a message, '
        'which is under both', (tester) async {
      for (final hebrew in [false, true]) {
        for (final scale in [1.0, 2.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          for (final error in [null, _message]) {
            await pumpInApp(
              tester,
              beside(errorText: error, inputWidth: 180),
              hebrew: hebrew,
            );
            final at = 'hebrew $hebrew, scale $scale, error ${error != null}';
            final box = tester.getRect(_box);
            final other = tester.getRect(find.byKey(button));
            expect(other.center.dy, box.center.dy, reason: at);
            expect(box.width, 180, reason: at);
            expect(
              hebrew ? box.left - other.right : other.left - box.right,
              ZodiannSpace.s2,
              reason: at,
            );
            if (error != null) {
              final message = tester.getRect(find.text(_message));
              expect(message.top, greaterThan(box.bottom), reason: at);
              expect(message.top, greaterThan(other.bottom), reason: at);
            }
            expect(tester.takeException(), isNull, reason: at);
          }
        }
      }
    });

    testWidgets('the box stays where a field without it has it', (
      tester,
    ) async {
      await pumpInApp(tester, beside(trailing: false, inputWidth: 180));
      final alone =
          tester.getRect(_box).top - tester.getRect(find.text('Anchor')).top;
      await pumpInApp(tester, beside(inputWidth: 180));
      final with_ =
          tester.getRect(_box).top - tester.getRect(find.text('Anchor')).top;
      expect(with_, alone);
    });

    testWidgets('a fixed input makes the field no wider than it needs, unless '
        'it has a message', (tester) async {
      Widget loose(Widget child) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: child,
          ),
        ],
      );
      ZodiannTextField field(String? error) => ZodiannTextField(
        label: 'Anchor',
        inputWidth: 180,
        errorText: error,
        trailing: const SizedBox(key: button, width: 100, height: 44),
      );
      await pumpInApp(tester, loose(field(null)));
      expect(
        tester.getSize(find.byType(ZodiannTextField)).width,
        180 + ZodiannSpace.s2 + 100,
      );
      await pumpInApp(tester, loose(field(_message)));
      expect(tester.getSize(find.byType(ZodiannTextField)).width, 400);
      await pumpInApp(tester, beside());
      expect(tester.getSize(find.byType(ZodiannTextField)).width, 400);
    });

    testWidgets('the control keeps its own semantics node, and the field is '
        'still one', (tester) async {
      final handle = tester.ensureSemantics();
      final c = TextEditingController(text: '4,000');
      addTearDown(c.dispose);
      await pumpInApp(tester, beside(controller: c, errorText: _message));
      final data = _textFieldNodes(tester).single.getSemanticsData();
      expect(data.label, 'Anchor');
      expect(data.hint, contains('cells'));
      expect(data.value, '4,000');
      final other = tester.getSemantics(find.byKey(button)).getSemanticsData();
      expect(other.label, 'Today');
      expect(other.hasAction(SemanticsAction.tap), isTrue);
      expect(find.bySemanticsLabel('Anchor'), findsOneWidget);
      final tappable = <String>[];
      void walk(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (!n.isMergedIntoParent &&
            d.hasAction(SemanticsAction.tap) &&
            !d.flagsCollection.isTextField) {
          tappable.add(d.label);
        }
        n.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      // ignore: deprecated_member_use
      walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
      expect(tappable, ['Today']);
      handle.dispose();
    });

    testWidgets('the label still focuses the field, the control still works', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var presses = 0;
      await pumpInApp(
        tester,
        beside(focusNode: node, onPressed: () => presses++),
      );
      await tester.tap(find.text('Anchor'));
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await tester.tap(find.byKey(button));
      expect(presses, 1);
    });

    testWidgets('adding and removing it keeps the text input', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await pumpInApp(tester, beside(trailing: false, focusNode: node));
      await tester.enterText(_editable, '12');
      final state = tester.state<EditableTextState>(_editable);
      for (final trailing in [true, false]) {
        await pumpInApp(tester, beside(trailing: trailing, focusNode: node));
        await tester.pump();
        expect(
          tester.state<EditableTextState>(_editable),
          same(state),
          reason: '$trailing',
        );
        expect(node.hasFocus, isTrue, reason: '$trailing');
        expect(state.textEditingValue.text, '12');
      }
    });
  });

  group('inline (ZOD-DAT-003: the Saved squares rename input)', () {
    testWidgets('hides the visible label, keeps it for the screen reader', (
      tester,
    ) async {
      await pumpInApp(tester, _field(label: 'Name of Spring', inline: true));
      expect(find.text('Name of Spring'), findsNothing);
      expect(find.bySemanticsLabel('Name of Spring'), findsOneWidget);
    });

    testWidgets('the box is 36 high, and 40 without inline', (tester) async {
      await pumpInApp(tester, _field(inline: true));
      expect(tester.getSize(_box).height, ZodiannSize.inlineField);
      expect(ZodiannSize.inlineField, 36);
      // The field is only as tall as its box: no label row above it.
      expect(tester.getSize(find.byType(ZodiannTextField)).height, 36);
      await pumpInApp(tester, _field());
      expect(tester.getSize(_box).height, 40);
    });

    testWidgets('focus shows the accent border and halo', (tester) async {
      await pumpInApp(tester, _field(inline: true));
      await tester.tap(_editable);
      await tester.pump();
      final s = _s(graphite);
      expect(_border(tester), s.accent);
      expect(_haloColor(tester), s.accentSoft);
    });

    testWidgets('an error still shows its message and the danger border', (
      tester,
    ) async {
      await pumpInApp(tester, _field(inline: true, errorText: _message));
      expect(find.text(_message), findsOneWidget);
      expect(_border(tester), _s(graphite).danger);
      expect(tester.getSize(_box).height, 36);
    });

    testWidgets('Hebrew RTL keeps the text at the start', (tester) async {
      final c = TextEditingController(text: 'שלום');
      addTearDown(c.dispose);
      await pumpInApp(
        tester,
        Directionality(
          textDirection: TextDirection.rtl,
          child: _field(controller: c, inline: true),
        ),
      );
      final box = tester.getRect(_box);
      final render = tester.state<EditableTextState>(_editable).renderEditable;
      final caret = render.localToGlobal(
        render.getLocalRectForCaret(const TextPosition(offset: 0)).topLeft,
      );
      // The value starts at the right edge, inside the 12 px padding.
      expect(caret.dx, greaterThan(box.center.dx));
    });
  });
}
