// ZOD-WHL-020: ZodiannSelectField, the closed field and the menu under it.
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

final List<ZodiannSelectOption<String?>> _options = [
  const ZodiannSelectOption(value: null, label: 'Any'),
  const ZodiannSelectOption(value: 'a', label: 'Alpha'),
  for (var i = 0; i < 28; i++)
    ZodiannSelectOption(value: 'n$i', label: 'Item $i'),
];

Future<List<String?>> _pump(
  WidgetTester tester, {
  String? value,
  bool enabled = true,
  bool ltr = false,
  double width = 320,
  Locale locale = const Locale('en'),
  double textScale = 1,
  Size window = const Size(800, 700),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = window;
  addTearDown(tester.view.reset);
  final changes = <String?>[];
  var current = value;
  await tester.pumpWidget(
    MaterialApp(
      theme: ZodiannTheme.graphite,
      locale: locale,
      localizationsDelegates: const [
        ZodiannLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: ZodiannLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: StatefulBuilder(
              builder: (context, setState) => ZodiannSelectField<String?>(
                label: 'Sign',
                options: _options,
                value: current,
                ltr: ltr,
                onChanged: enabled
                    ? (v) {
                        changes.add(v);
                        setState(() => current = v);
                      }
                    : null,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return changes;
}

Finder get _box => find.byKey(ZodiannSelectField.boxKey);
Finder _item(String label) => find.widgetWithText(MenuItemButton, label);
bool get _open => find.byType(MenuItemButton).evaluate().isNotEmpty;
Finder get _chevron => find.byWidgetPredicate(
  (w) => w is ZodiannIcon && w.icon == ZodiannIcons.chevD,
);
ZodiannSurfaces get _s => ZodiannTheme.graphite.extension<ZodiannSurfaces>()!;

Future<void> _tapBox(WidgetTester tester) async {
  await tester.tap(_box);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('closed field shows label and current value, 40 px box, '
      'chevron at the end', (tester) async {
    await _pump(tester, value: 'a');
    expect(find.text('Sign'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(tester.getSize(_box), const Size(320, 40));
    expect(tester.getTopRight(_chevron).dx, closeTo(320 - 13, 1));
    expect(_open, isFalse);
  });

  testWidgets('tap opens the menu; choosing calls onChanged and closes', (
    tester,
  ) async {
    final changes = await _pump(tester);
    await _tapBox(tester);
    expect(_open, isTrue);
    await tester.tap(_item('Alpha'));
    await tester.pumpAndSettle();
    expect(changes, ['a']);
    expect(_open, isFalse);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('a tap on the label opens the menu; the hit target is at least '
      '44 high', (tester) async {
    await _pump(tester);
    expect(
      tester.getSize(find.byType(ZodiannSelectField<String?>)).height,
      greaterThanOrEqualTo(44),
    );
    await tester.tap(find.text('Sign'));
    await tester.pumpAndSettle();
    expect(_open, isTrue);
  });

  testWidgets('choosing the null option calls onChanged(null)', (tester) async {
    final changes = await _pump(tester, value: 'a');
    await _tapBox(tester);
    await tester.tap(_item('Any'));
    await tester.pumpAndSettle();
    expect(changes, [null]);
  });

  testWidgets('choosing the current value does not call onChanged', (
    tester,
  ) async {
    final changes = await _pump(tester, value: 'a');
    await _tapBox(tester);
    await tester.tap(_item('Alpha'));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    expect(_open, isFalse);
  });

  testWidgets('Enter opens, arrow and Enter choose, Escape closes and focus '
      'returns', (tester) async {
    final changes = await _pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final fieldFocus = FocusManager.instance.primaryFocus;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_open, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(changes, ['a']);
    expect(_open, isFalse);
    expect(FocusManager.instance.primaryFocus, fieldFocus);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(_open, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_open, isFalse);
    expect(FocusManager.instance.primaryFocus, fieldFocus);
  });

  testWidgets('null onChanged: disabled opacity 0.45, no menu, semantics '
      'disabled', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, enabled: false);
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: _box, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, 0.45);
    await _tapBox(tester);
    expect(_open, isFalse);
    final node = tester.getSemantics(_box);
    expect(node.getSemanticsData().flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('the menu is at most 320 high, as wide as the field, and shows '
      'a selected item far down the list', (tester) async {
    await _pump(tester, value: 'n27');
    await _tapBox(tester);
    final scroll = find.ancestor(
      of: _item('Item 27'),
      matching: find.byType(SingleChildScrollView),
    );
    final menu = tester.getRect(scroll.first);
    expect(menu.height, lessThanOrEqualTo(ZodiannSize.selectMenuMaxHeight));
    expect(menu.width, closeTo(320, 2));
    final item = tester.getRect(_item('Item 27'));
    expect(item.top, greaterThanOrEqualTo(menu.top - 1));
    expect(item.bottom, lessThanOrEqualTo(menu.bottom + 1));
    expect(item.height, greaterThanOrEqualTo(44));
  });

  testWidgets('the selected item has the accent-soft fill and the 3 px start '
      'bar', (tester) async {
    await _pump(tester, value: 'a');
    await _tapBox(tester);
    final style = tester.widget<MenuItemButton>(_item('Alpha')).style!;
    expect(style.backgroundColor!.resolve({}), _s.accentSoft);
    final bar = find.descendant(
      of: _item('Alpha'),
      matching: find.byKey(ZodiannSelectField.selectedBarKey),
    );
    expect(tester.getSize(bar).width, ZodiannSize.tableSelectedBar);
    expect(
      tester.getTopLeft(bar).dx,
      closeTo(tester.getTopLeft(_item('Alpha')).dx, 0.5),
    );
    expect(
      find.descendant(
        of: _item('Any'),
        matching: find.byKey(ZodiannSelectField.selectedBarKey),
      ),
      findsNothing,
    );
  });

  testWidgets('Hebrew: chevron at the left, an ltr value starts at the '
      'physical left', (tester) async {
    await _pump(tester, value: 'a', ltr: true, locale: const Locale('he'));
    final chevron = tester.getRect(_chevron);
    final value = tester.getRect(find.text('Alpha'));
    expect(chevron.left, closeTo(13, 1));
    expect(value.left, greaterThanOrEqualTo(chevron.right));
    expect(value.left, lessThan(60));
    expect(
      tester.widget<Text>(find.text('Alpha')).textDirection,
      TextDirection.ltr,
    );
  });

  testWidgets('Hebrew: a value without ltr starts at the right edge (L-5), an '
      'ltr value at the left (L-7)', (tester) async {
    await _pump(tester, value: 'a', locale: const Locale('he'));
    final box = tester.getRect(_box);
    final plain = tester.getRect(find.text('Alpha'));
    expect(plain.right, greaterThan(box.center.dx));
    expect(box.right - plain.right, lessThan(30));
    await _pump(tester, value: 'a', ltr: true, locale: const Locale('he'));
    final pinned = tester.getRect(find.text('Alpha'));
    expect(pinned.left, lessThan(box.center.dx));
  });

  testWidgets('semantics: one button with the label and the value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, value: 'a');
    final data = tester.getSemantics(_box).getSemanticsData();
    expect(data.label, 'Sign');
    expect(data.value, 'Alpha');
    expect(data.flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  testWidgets('320 wide at text scale 2.0: no overflow closed or open', (
    tester,
  ) async {
    await _pump(
      tester,
      value: 'a',
      width: 120,
      textScale: 2,
      window: const Size(320, 640),
    );
    await _tapBox(tester);
    expect(_open, isTrue);
    expect(tester.takeException(), isNull);
  });
}
