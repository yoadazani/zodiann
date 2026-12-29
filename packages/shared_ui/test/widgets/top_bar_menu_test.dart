// ZOD-XLS-014: an optional menu on a ZodiannTopBarAction (the Square screen's
// Export action opens "Export to Excel" / "Export cell list (CSV)").
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  required List<ZodiannTopBarMenuItem> menu,
  double width = 1440,
  bool rtl = false,
  VoidCallback? onPressed,
  String? hint = 'Export options',
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final base = ZodiannTheme.graphite;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: rtl ? withZodiannScript(base, ZodiannScript.hebrew) : base,
      builder: (context, child) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: child!,
      ),
      home: Scaffold(
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(ZodiannTopBar.heightFor(width)),
          child: ZodiannTopBar(
            title: 'Title',
            subtitle: 'Subtitle',
            menuLabel: 'Open menu',
            onMenuPressed: () {},
            actions: [
              ZodiannTopBarAction(
                icon: ZodiannIcons.download,
                label: 'Export to Excel',
                variant: ZodiannButtonVariant.primary,
                onPressed: onPressed,
                menu: menu,
                menuHint: hint,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

List<ZodiannTopBarMenuItem> _items(List<String> log, {bool enabled = true}) => [
  ZodiannTopBarMenuItem(
    label: 'Excel item',
    onPressed: enabled ? () => log.add('xlsx') : null,
  ),
  ZodiannTopBarMenuItem(
    label: 'CSV item',
    onPressed: enabled ? () => log.add('csv') : null,
  ),
];

Finder get _action => find.byType(ZodiannButton);

void main() {
  testWidgets('a tap opens the menu and shows both items', (tester) async {
    final log = <String>[];
    await _pump(tester, menu: _items(log));
    expect(find.text('Excel item'), findsNothing);
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(find.text('Excel item'), findsOneWidget);
    expect(find.text('CSV item'), findsOneWidget);
    expect(log, isEmpty);
  });

  testWidgets('a second tap closes the menu', (tester) async {
    await _pump(tester, menu: _items([]));
    await tester.tap(_action);
    await tester.pumpAndSettle();
    await tester.tap(_action, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('CSV item'), findsNothing);
  });

  testWidgets('choosing an item calls its callback once and closes', (
    tester,
  ) async {
    final log = <String>[];
    await _pump(tester, menu: _items(log));
    await tester.tap(_action);
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSV item'));
    await tester.pumpAndSettle();
    expect(log, ['csv']);
    expect(find.text('CSV item'), findsNothing);
  });

  testWidgets('the menu action ignores onPressed', (tester) async {
    var plain = 0;
    final log = <String>[];
    await _pump(tester, menu: _items(log), onPressed: () => plain++);
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(plain, 0);
    expect(find.text('Excel item'), findsOneWidget);
  });

  testWidgets('every item null disables the action', (tester) async {
    final log = <String>[];
    await _pump(tester, menu: _items(log, enabled: false));
    expect(tester.widget<ZodiannButton>(_action).onPressed, isNull);
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(find.text('Excel item'), findsNothing);
  });

  testWidgets('one enabled item keeps the action enabled', (tester) async {
    await _pump(
      tester,
      menu: [
        const ZodiannTopBarMenuItem(label: 'A', onPressed: null),
        ZodiannTopBarMenuItem(label: 'B', onPressed: () {}),
      ],
    );
    expect(tester.widget<ZodiannButton>(_action).onPressed, isNotNull);
  });

  testWidgets('the button keeps its label as the accessible name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, menu: _items([]));
    expect(
      tester.getSemantics(find.text('Export to Excel')),
      isSemantics(label: 'Export to Excel', isButton: true, isEnabled: true),
    );
    handle.dispose();
  });

  testWidgets('the menu is exposed: hint, and the expanded state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, menu: _items([]));
    SemanticsNode node() => tester.getSemantics(find.byType(ZodiannButton));
    expect(node().hint, 'Export options');
    expect(
      node(),
      isSemantics(
        hasExpandedState: true,
        isExpanded: false,
        hint: "Export options",
      ),
    );

    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(node(), isSemantics(hasExpandedState: true, isExpanded: true));
    handle.dispose();
  });

  testWidgets('the keyboard opens it and reaches the first item', (
    tester,
  ) async {
    final log = <String>[];
    await _pump(tester, menu: _items(log));
    // Focus the action, then activate it with the keyboard.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (var i = 0; i < 4 && !_hasFocus(tester); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    expect(_hasFocus(tester), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Excel item'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(log, ['xlsx']);
  });

  testWidgets('the first enabled item takes the focus', (tester) async {
    final log = <String>[];
    await _pump(
      tester,
      menu: [
        const ZodiannTopBarMenuItem(label: 'Off', onPressed: null),
        ZodiannTopBarMenuItem(label: 'On', onPressed: () => log.add('on')),
      ],
    );
    await tester.tap(_action);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(log, ['on']);
  });

  testWidgets('at phone width the icon button opens the same menu', (
    tester,
  ) async {
    final log = <String>[];
    await _pump(tester, menu: _items(log), width: 390);
    expect(find.byType(ZodiannButton), findsNothing);
    final icon = find.byWidgetPredicate(
      (w) => w is ZodiannIconButton && w.semanticLabel == 'Export to Excel',
    );
    expect(tester.widget<ZodiannIconButton>(icon).onPressed, isNotNull);
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(find.text('Excel item'), findsOneWidget);
    expect(tester.widget<ZodiannIconButton>(icon).expanded, isTrue);
    await tester.tap(find.text('Excel item'));
    await tester.pumpAndSettle();
    expect(log, ['xlsx']);
  });

  testWidgets('in Hebrew the layout mirrors and the menu still opens', (
    tester,
  ) async {
    final log = <String>[];
    await _pump(tester, menu: _items(log), rtl: true);
    // The action sits at the end edge, which is the left one in RTL.
    expect(tester.getCenter(_action).dx, lessThan(720));
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(find.text('Excel item'), findsOneWidget);
  });

  testWidgets('an action without a menu is unchanged', (tester) async {
    var taps = 0;
    tester.view.physicalSize = const Size(1440, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ZodiannTheme.graphite,
        home: Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: ZodiannTopBar(
              title: 't',
              subtitle: 's',
              menuLabel: 'm',
              onMenuPressed: () {},
              actions: [
                ZodiannTopBarAction(
                  icon: ZodiannIcons.save,
                  label: 'Save',
                  onPressed: () => taps++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(ZodiannButton));
    expect(taps, 1);
    expect(find.byType(MenuAnchor), findsNothing);
  });
}

bool _hasFocus(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var inside = false;
  context.visitAncestorElements((e) {
    if (e.widget is ZodiannButton) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}
