// ZOD-UI-011 Task 3: ZodiannToastHost, the bottom-centre layer. It draws the
// controller's toasts above its child without changing the child's layout, and
// delivers the user's taps (dismiss, Stop, Share) to the controller.
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/load_bundled_fonts.dart';

const Size _screen = Size(800, 600);

/// What the page under the host records: the constraints it was given and the
/// taps it received.
class _Page {
  BoxConstraints? constraints;
  final List<Offset> taps = [];
}

Widget _page(_Page page) => LayoutBuilder(
  builder: (context, constraints) {
    page.constraints = constraints;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => page.taps.add(d.globalPosition),
      child: const SizedBox.expand(),
    );
  },
);

Future<void> _pump(
  WidgetTester tester,
  ZodiannToastController? controller,
  _Page page, {
  Size size = _screen,
  double paddingBottom = 0,
  double insetsBottom = 0,
  double textScale = 1,
  bool hebrew = false,
  ThemeData? theme,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(bottom: paddingBottom);
  tester.view.viewPadding = FakeViewPadding(bottom: paddingBottom);
  tester.view.viewInsets = FakeViewPadding(bottom: insetsBottom);
  addTearDown(tester.view.reset);
  final child = _page(page);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? ZodiannTheme.graphite,
      builder: (context, w) {
        final scaled = MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: w!,
        );
        return hebrew
            ? Directionality(textDirection: TextDirection.rtl, child: scaled)
            : scaled;
      },
      home: controller == null
          ? child
          : ZodiannToastHost(controller: controller, child: child),
    ),
  );
}

ZodiannToastSpec _saved(
  String m, {
  VoidCallback? onShare,
  VoidCallback? onDismissed,
  String dismissLabel = 'Dismiss',
}) => ZodiannToastSpec.saved(
  message: m,
  shareLabel: 'Share',
  onShare: onShare ?? () {},
  dismissLabel: dismissLabel,
  onDismissed: onDismissed,
);

ZodiannToastSpec _canceled(String m) =>
    ZodiannToastSpec.canceled(message: m, dismissLabel: 'Dismiss');

ZodiannToastSpec _error(String m) =>
    ZodiannToastSpec.error(message: m, dismissLabel: 'Dismiss');

ZodiannToastSpec _preparing(String m, [double p = 0.3]) =>
    ZodiannToastSpec.preparing(message: m, progress: p);

ZodiannToastSpec _computing(String m, {VoidCallback? onStop, double p = 0.2}) =>
    ZodiannToastSpec.computing(
      message: m,
      progress: p,
      stopLabel: 'Stop',
      onStop: onStop ?? () {},
    );

Rect _rectOf(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(ZodiannToast)).first,
);

void main() {
  setUpAll(loadBundledFonts);

  group('layout', () {
    testWidgets('with no toasts the child sees the same constraints and has '
        'the same rect as without the host', (tester) async {
      final bare = _Page();
      await _pump(tester, null, bare);
      final wrapped = _Page();
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, wrapped);
      expect(wrapped.constraints, bare.constraints);
      expect(wrapped.constraints!.isTight, isTrue);
    });

    testWidgets('a loose parent stays loose: the host does not force the '
        'child to fill (the constraints pass through)', (tester) async {
      final bare = _Page();
      final wrapped = _Page();
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _screen;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ZodiannTheme.graphite,
          home: Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: Align(
                child: ZodiannToastHost(
                  controller: c,
                  child: LayoutBuilder(
                    builder: (context, k) {
                      wrapped.constraints = k;
                      return const SizedBox(width: 50, height: 50);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ZodiannTheme.graphite,
          home: Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: Align(
                child: LayoutBuilder(
                  builder: (context, k) {
                    bare.constraints = k;
                    return const SizedBox(width: 50, height: 50);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      expect(wrapped.constraints, bare.constraints);
      expect(wrapped.constraints!.isTight, isFalse);
    });

    testWidgets('with toasts the child keeps its constraints, and taps on '
        'the page outside the toasts still reach it', (tester) async {
      final page = _Page();
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, page);
      final before = page.constraints;
      c.show(_error('Export failed'));
      await tester.pump();
      expect(page.constraints, before);
      await tester.tapAt(const Offset(400, 100));
      await tester.tapAt(const Offset(20, 590)); // beside the toast
      await tester.tapAt(const Offset(780, 590));
      // The empty space directly above the toast, inside the list's maximum
      // height, is the page too.
      await tester.tapAt(const Offset(400, 400));
      expect(page.taps, hasLength(4));
    });

    testWidgets('a tap on a toast does not reach the page', (tester) async {
      final page = _Page();
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, page);
      c.show(_preparing('Preparing file'));
      await tester.pump();
      await tester.tap(find.text('Preparing file'));
      expect(page.taps, isEmpty);
    });
  });

  group('placement', () {
    testWidgets('bottom-centre, 16 above the safe area, at most 480 wide', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page(), paddingBottom: 34);
      c.show(_error('Export failed'));
      await tester.pump();
      final r = _rectOf(tester, 'Export failed');
      expect(r.bottom, _screen.height - 34 - ZodiannSpace.s4);
      expect(r.width, ZodiannSize.toastMaxWidth);
      expect(r.center.dx, _screen.width / 2);
    });

    testWidgets('on a phone it is the full width minus a 16 gutter', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page(), size: const Size(360, 640));
      c.show(_error('Export failed'));
      await tester.pump();
      final r = _rectOf(tester, 'Export failed');
      expect(r.left, ZodiannSpace.s4);
      expect(r.right, 360 - ZodiannSpace.s4);
    });

    testWidgets('with the keyboard open the whole stack moves to the top, '
        'below the top safe area, and returns to the bottom when it closes', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page(), paddingBottom: 34);
      c.show(_error('first'));
      c.show(_error('second'));
      await tester.pump();
      final bottomRect = _rectOf(tester, 'second');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(_rectOf(tester, 'first').top, ZodiannSpace.s4);
      expect(
        _rectOf(tester, 'second').top,
        greaterThan(_rectOf(tester, 'first').top),
        reason: 'the order is kept',
      );
      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsOneWidget);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      expect(_rectOf(tester, 'second'), bottomRect);
    });

    testWidgets('under a Scaffold the keyboard still moves the stack up top '
        'and never covers the focused field', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _screen;
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ZodiannTheme.graphite,
          home: Scaffold(
            body: ZodiannToastHost(
              controller: c,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 900),
                    TextField(focusNode: focus),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 12; i++) {
        c.show(_error('toast $i'));
      }
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byType(TextField),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      // What Flutter does for a focused field when the keyboard opens.
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(TextField));
      final stack = tester.getRect(find.byType(ListView));
      expect(stack.top, lessThan(100), reason: 'at the top');
      expect(stack.overlaps(field), isFalse);
      expect(field.bottom, lessThanOrEqualTo(_screen.height - 300));
    });

    testWidgets('right to left and both themes build', (tester) async {
      for (final theme in [ZodiannTheme.graphite, ZodiannTheme.porcelain]) {
        final c = ZodiannToastController();
        await _pump(tester, c, _Page(), hebrew: true, theme: theme);
        c.show(_saved('נשמר'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('נשמר'), findsOneWidget);
        c.dispose();
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('order and coexistence', () {
    testWidgets('toasts appear top to bottom in insertion order, an update '
        'changes only its own, and a progress and a saved toast are both '
        'visible', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      final a = c.show(_preparing('first'));
      c.show(_saved('second'));
      c.show(_canceled('third'));
      await tester.pump();
      final tops = [
        for (final t in ['first', 'second', 'third']) _rectOf(tester, t).top,
      ];
      expect(tops, [...tops]..sort());
      final secondElement = tester.element(find.text('second'));
      final thirdElement = tester.element(find.text('third'));
      a.update(_preparing('first, updated', 0.9));
      await tester.pump();
      expect(find.text('first, updated'), findsOneWidget);
      expect(tester.element(find.text('second')), same(secondElement));
      expect(tester.element(find.text('third')), same(thirdElement));
      expect(
        _rectOf(tester, 'first, updated').top,
        tops[0],
        reason: 'an update keeps its place',
      );
    });

    testWidgets('no timer removes a toast: after an hour all are still '
        'there', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      c.show(_preparing('p'));
      c.show(_saved('s'));
      c.show(_canceled('c'));
      c.show(_error('e'));
      await tester.pump(const Duration(hours: 1));
      for (final t in ['p', 's', 'c', 'e']) {
        expect(find.text(t), findsOneWidget);
      }
    });

    testWidgets('a toast is at its final place after one pump: no animation', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      c.show(_error('Export failed'));
      await tester.pump();
      final first = _rectOf(tester, 'Export failed');
      await tester.pumpAndSettle();
      expect(_rectOf(tester, 'Export failed'), first);
    });
  });

  group('user actions', () {
    testWidgets('tapping a dismissible toast removes it and calls '
        'onDismissed, never the action', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      var dismissed = 0;
      var shared = 0;
      c.show(
        _saved(
          'Saved',
          onShare: () => shared++,
          onDismissed: () => dismissed++,
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Saved'));
      await tester.pump();
      expect((dismissed, shared), (1, 0));
      expect(find.text('Saved'), findsNothing);
    });

    testWidgets('Stop and Share fire once even on two taps in one frame', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      var stops = 0;
      var shares = 0;
      c.show(_computing('Computing', onStop: () => stops++));
      c.show(_saved('Saved', onShare: () => shares++));
      await tester.pump();
      await tester.tap(find.text('Stop'));
      await tester.tap(find.text('Stop'));
      await tester.tap(find.text('Share'));
      await tester.tap(find.text('Share'));
      expect((stops, shares), (1, 1));
    });

    testWidgets('a Stop tap that lands after the operation finished (the '
        'toast became a saved one, not yet redrawn) does not share', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      var stops = 0;
      var shares = 0;
      final h = c.show(_computing('Computing', onStop: () => stops++));
      await tester.pump();
      h.update(_saved('Saved', onShare: () => shares++));
      await tester.tap(find.text('Stop'));
      expect((stops, shares), (0, 0));
      await tester.pump();
      await tester.tap(find.text('Share'));
      expect(shares, 1);
    });

    testWidgets('a spent action is drawn disabled until the action is '
        'replaced', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      final h = c.show(_computing('Computing 20%'));
      await tester.pump();
      Finder stop() => find.ancestor(
        of: find.text('Stop'),
        matching: find.byType(ZodiannPressable),
      );
      expect(tester.widget<ZodiannPressable>(stop()).onPressed, isNotNull);
      await tester.tap(find.text('Stop'));
      await tester.pump();
      expect(tester.widget<ZodiannPressable>(stop()).onPressed, isNull);
      h.update(_computing('Computing 40%', p: 0.4));
      await tester.pump();
      expect(
        tester.widget<ZodiannPressable>(stop()).onPressed,
        isNull,
        reason: 'a progress tick does not re-arm Stop',
      );
    });

    testWidgets('a tap and the keys on a progress toast do nothing', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      c.show(_preparing('Preparing file'));
      await tester.pump();
      await tester.tap(find.text('Preparing file'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Preparing file'), findsOneWidget);
    });

    testWidgets('the dismiss hint is the spec\'s dismissLabel, through the '
        'host', (tester) async {
      final handle = tester.ensureSemantics();
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      c.show(_saved('Saved', dismissLabel: 'Dismiss this message'));
      await tester.pump();
      SemanticsNode? node;
      void walk(SemanticsNode n) {
        if (n.getSemanticsData().label == 'Saved') node = n;
        n.visitChildren((k) {
          walk(k);
          return true;
        });
      }

      walk(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      expect(node!.getSemanticsData().hint, 'Dismiss this message');
      handle.dispose();
    });
  });

  group('swipe to dismiss', () {
    Future<void> swipe(WidgetTester tester, String text, double dx) async {
      await tester.fling(find.text(text), Offset(dx, 0), 2000);
      await tester.pumpAndSettle();
    }

    testWidgets('English (left to right): a swipe left dismisses a result '
        'toast once, runs onDismissed and not the action; a swipe right '
        'does not', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      var dismissed = 0;
      var shared = 0;
      c.show(
        _saved(
          'Saved',
          onShare: () => shared++,
          onDismissed: () => dismissed++,
        ),
      );
      await tester.pump();
      await swipe(tester, 'Saved', 500);
      expect(find.text('Saved'), findsOneWidget, reason: 'right: no');
      await swipe(tester, 'Saved', -500);
      expect(find.text('Saved'), findsNothing);
      expect((dismissed, shared), (1, 0));
      expect(c.entries, isEmpty);
    });

    testWidgets('Hebrew (right to left): a swipe right dismisses; a swipe '
        'left does not', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page(), hebrew: true);
      c.show(_canceled('בוטל'));
      await tester.pump();
      await swipe(tester, 'בוטל', -500);
      expect(find.text('בוטל'), findsOneWidget, reason: 'left: no');
      await swipe(tester, 'בוטל', 500);
      expect(find.text('בוטל'), findsNothing);
    });

    testWidgets('saved, canceled and error all swipe away; a progress toast '
        'never does, in either direction or language', (tester) async {
      for (final hebrew in [false, true]) {
        final c = ZodiannToastController();
        await _pump(tester, c, _Page(), hebrew: hebrew);
        final out = hebrew ? 500.0 : -500.0;
        c.show(_preparing('prep'));
        c.show(_computing('comp'));
        c.show(_saved('s'));
        c.show(_canceled('c'));
        c.show(_error('e'));
        await tester.pump();
        for (final t in ['s', 'c', 'e']) {
          await swipe(tester, t, out);
          expect(find.text(t), findsNothing, reason: '$t hebrew=$hebrew');
        }
        for (final t in ['prep', 'comp']) {
          final at = _rectOf(tester, t);
          await swipe(tester, t, out);
          await swipe(tester, t, -out);
          expect(find.text(t), findsOneWidget, reason: '$t hebrew=$hebrew');
          expect(_rectOf(tester, t), at, reason: '$t does not even move');
        }
        expect(c.entries, hasLength(2));
        c.dispose();
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a result that was a progress toast a moment ago swipes '
        'away once it is a result, and the others keep their place', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      final h = c.show(_computing('comp'));
      c.show(_error('other'));
      await tester.pump();
      final before = _rectOf(tester, 'other');
      h.update(_saved('done'));
      await tester.pump();
      await swipe(tester, 'done', -500);
      expect(find.text('done'), findsNothing);
      expect(find.text('other'), findsOneWidget);
      expect(_rectOf(tester, 'other').bottom, before.bottom);
    });

    testWidgets('no timer: a swiped-out stack of results leaves later toasts '
        'in place and the keyboard still moves the rest to the top', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      c.show(_error('a'));
      c.show(_error('b'));
      await tester.pump();
      await swipe(tester, 'a', -500);
      expect(find.text('b'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(_rectOf(tester, 'b').top, ZodiannSpace.s4);
    });
  });

  group('many toasts', () {
    testWidgets('twelve toasts fill exactly half the height and scroll: the '
        'newest is visible, the oldest is reached by scrolling and a Stop '
        'at position 0 is then hittable', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      var stops = 0;
      c.show(_computing('toast 0', onStop: () => stops++));
      for (var i = 1; i < 12; i++) {
        c.show(_error('toast $i'));
      }
      await tester.pump();
      final list = find.byType(ListView);
      expect(tester.getSize(list).height, _screen.height / 2);
      expect(find.text('toast 11'), findsOneWidget);
      expect(find.text('toast 0'), findsNothing);
      await tester.drag(list, const Offset(0, 4000));
      await tester.pump();
      expect(find.text('toast 0'), findsOneWidget);
      await tester.tap(find.text('Stop'));
      expect(stops, 1);
    });

    testWidgets('showing a toast while scrolled up brings the newest into '
        'view; an update or a dismissal does not move the scroll', (
      tester,
    ) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      final first = c.show(_error('toast 0'));
      for (var i = 1; i < 12; i++) {
        c.show(_error('toast $i'));
      }
      await tester.pump();
      final list = find.byType(ListView);
      await tester.drag(list, const Offset(0, 4000));
      await tester.pump();
      final scrolled = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      expect(scrolled, greaterThan(0));
      first.update(_error('toast 0, changed'));
      await tester.pump();
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        scrolled,
      );
      c.show(_error('brand new'));
      await tester.pump();
      expect(find.text('brand new'), findsOneWidget);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        0,
      );
    });

    testWidgets('five long messages at text scale 2 stay within half the '
        'height with no overflow', (tester) async {
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page(), textScale: 2);
      final long = List.filled(
        4,
        'Export failed: not enough storage space.',
      ).join(' ');
      for (var i = 0; i < 5; i++) {
        c.show(_error('$i $long'));
      }
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(ListView)).height,
        lessThanOrEqualTo(_screen.height / 2),
      );
    });
  });

  group('screen reader', () {
    final announcements = <String>[];
    setUp(() {
      announcements.clear();
    });

    Future<void> mock(WidgetTester tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            message,
          ) async {
            final m = message as Map<dynamic, dynamic>;
            if (m['type'] == 'announce') {
              announcements.add((m['data'] as Map)['message'] as String);
            }
            return null;
          });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            ),
      );
    }

    testWidgets('a progress toast is announced once when it appears, not on '
        'each update and not when it turns into a result', (tester) async {
      await mock(tester);
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      final h = c.show(_computing('Computing 10%', p: 0.1));
      await tester.pump();
      await tester.pump();
      expect(announcements, ['Computing 10%']);
      h.update(_computing('Computing 50%', p: 0.5));
      await tester.pump();
      await tester.pump();
      h.update(_error('Computation failed'));
      await tester.pump();
      await tester.pump();
      expect(announcements, ['Computing 10%']);
    });

    testWidgets('a result is not announced by the host: its live region '
        'does it', (tester) async {
      await mock(tester);
      final handle = tester.ensureSemantics();
      final c = ZodiannToastController();
      addTearDown(c.dispose);
      await _pump(tester, c, _Page());
      c.show(_saved('Saved'));
      await tester.pump();
      await tester.pump();
      expect(announcements, isEmpty);
      var live = 0;
      void walk(SemanticsNode n) {
        if (n.getSemanticsData().flagsCollection.isLiveRegion) live++;
        n.visitChildren((k) {
          walk(k);
          return true;
        });
      }

      walk(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      expect(live, 1);
      handle.dispose();
    });
  });

  group('lifetime', () {
    testWidgets('a handle updated or dismissed after the host is gone '
        'throws nothing', (tester) async {
      final c = ZodiannToastController();
      await _pump(tester, c, _Page());
      final h = c.show(_preparing('p'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      expect(h.update(_error('late')), isTrue);
      expect(h.dismiss(), isTrue);
      c.dispose();
      expect(h.update(_error('later')), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('swapping the controller moves the listener', (tester) async {
      final a = ZodiannToastController();
      final b = ZodiannToastController();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await _pump(tester, a, _Page());
      a.show(_error('from a'));
      await tester.pump();
      expect(find.text('from a'), findsOneWidget);
      await _pump(tester, b, _Page());
      b.show(_error('from b'));
      await tester.pump();
      expect(find.text('from b'), findsOneWidget);
      expect(find.text('from a'), findsNothing);
      a.show(_error('a again'));
      await tester.pump();
      expect(find.text('a again'), findsNothing);
    });
  });
}
