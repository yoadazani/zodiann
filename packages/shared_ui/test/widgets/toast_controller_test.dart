// ZOD-UI-011 Task 2: the toast specs, controller and handles. The lifecycle and
// coexistence rules (D5, D7, D8, D9): every operation owns a handle that can
// only touch its own toast; nothing is evicted, capped or timed out; an
// action fires once until it is replaced; dismissing is never an error.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannToastSpec _preparing(double p, [String m = 'Preparing file.xlsx']) =>
    ZodiannToastSpec.preparing(message: m, progress: p);

ZodiannToastSpec _computing(
  double p, {
  required VoidCallback onStop,
  String stopLabel = 'Stop',
}) => ZodiannToastSpec.computing(
  message: 'Computing crossings, ${(p * 100).round()}%',
  progress: p,
  stopLabel: stopLabel,
  onStop: onStop,
);

ZodiannToastSpec _saved({VoidCallback? onShare, VoidCallback? onDismissed}) =>
    ZodiannToastSpec.saved(
      message: 'Saved file.xlsx',
      shareLabel: 'Share',
      onShare: onShare ?? () {},
      dismissLabel: 'Dismiss',
      onDismissed: onDismissed,
    );

ZodiannToastSpec _canceled({VoidCallback? onDismissed}) =>
    ZodiannToastSpec.canceled(
      message: 'Export canceled',
      dismissLabel: 'Dismiss',
      onDismissed: onDismissed,
    );

ZodiannToastSpec _error([String m = 'Export failed']) =>
    ZodiannToastSpec.error(message: m, dismissLabel: 'Dismiss');

/// A controller that counts its notifications.
({ZodiannToastController controller, List<int> notifications}) _make() {
  final c = ZodiannToastController();
  final n = <int>[0];
  c.addListener(() => n[0]++);
  return (controller: c, notifications: n);
}

void main() {
  group('the specs', () {
    test('each factory fixes its kind, action and dismissal', () {
      final p = _preparing(0.4);
      expect(p.kind, ZodiannToastKind.progress);
      expect(p.progress, 0.4);
      expect(p.actionLabel, isNull);
      final c = _computing(0.18, onStop: () {});
      expect(c.kind, ZodiannToastKind.progress);
      expect(c.actionLabel, 'Stop');
      expect(c.onAction, isNotNull);
      final s = _saved();
      expect(s.kind, ZodiannToastKind.saved);
      expect(s.actionLabel, 'Share');
      expect(s.dismissLabel, 'Dismiss');
      expect(s.progress, isNull);
      expect(_canceled().kind, ZodiannToastKind.canceled);
      expect(_error().kind, ZodiannToastKind.error);
      expect(_error().actionLabel, isNull);
    });

    test('a progress fraction outside 0 to 1 is rejected', () {
      expect(() => _preparing(1.1), throwsAssertionError);
      expect(() => _preparing(-0.1), throwsAssertionError);
    });
  });

  group('lifecycle', () {
    test('show adds one entry and notifies once; the list is in insertion '
        'order and cannot be modified', () {
      final m = _make();
      final c = m.controller;
      final a = c.show(_preparing(0.1));
      expect(m.notifications[0], 1);
      c.show(_error());
      expect(c.entries.map((e) => e.spec.kind), [
        ZodiannToastKind.progress,
        ZodiannToastKind.error,
      ]);
      expect(a.isActive, isTrue);
      expect(() => c.entries.removeLast(), throwsUnsupportedError);
      c.dispose();
    });

    test('update replaces that entry in place and leaves every other entry '
        'identical', () {
      final c = ZodiannToastController();
      final a = c.show(_preparing(0.1));
      c.show(_error('b'));
      c.show(_canceled());
      final before = List.of(c.entries);
      expect(a.update(_preparing(0.5)), isTrue);
      expect(c.entries[0].id, before[0].id);
      expect(c.entries[0].spec.progress, 0.5);
      expect(identical(c.entries[1], before[1]), isTrue);
      expect(identical(c.entries[2], before[2]), isTrue);
      c.dispose();
    });

    test('dismiss removes only its own; a second dismiss or an update after '
        'it returns false and notifies nothing', () {
      final m = _make();
      final c = m.controller;
      final a = c.show(_preparing(0.1));
      final b = c.show(_error());
      final n = m.notifications[0];
      expect(a.dismiss(), isTrue);
      expect(c.entries.map((e) => e.id), [c.entries.single.id]);
      expect(c.entries.single.spec.kind, ZodiannToastKind.error);
      expect(m.notifications[0], n + 1);
      expect(a.dismiss(), isFalse);
      expect(a.update(_preparing(0.9)), isFalse);
      expect(m.notifications[0], n + 1);
      expect(a.isActive, isFalse);
      expect(b.isActive, isTrue);
      c.dispose();
    });

    test('a dismissed toast is not resurrected by a later update', () {
      final c = ZodiannToastController();
      final a = c.show(_preparing(0.1));
      a.dismiss();
      a.update(_error());
      expect(c.entries, isEmpty);
      c.dispose();
    });
  });

  group('coexistence', () {
    test('two progress toasts update independently', () {
      final c = ZodiannToastController();
      final export = c.show(_preparing(0.1, 'Preparing file.xlsx'));
      final compute = c.show(_computing(0.0, onStop: () {}));
      final computeEntry = c.entries[1];
      export.update(_preparing(0.7, 'Preparing file.xlsx'));
      expect(identical(c.entries[1], computeEntry), isTrue);
      final exportEntry = c.entries[0];
      compute.update(_computing(0.4, onStop: () {}));
      expect(identical(c.entries[0], exportEntry), isTrue);
      expect(c.entries[0].spec.progress, 0.7);
      expect(c.entries[1].spec.progress, 0.4);
      c.dispose();
    });

    test('a terminal toast shown while two progress toasts are active leaves '
        'both', () {
      final c = ZodiannToastController();
      c.show(_preparing(0.1));
      c.show(_computing(0.2, onStop: () {}));
      c.show(_saved());
      expect(c.entries.map((e) => e.spec.kind), [
        ZodiannToastKind.progress,
        ZodiannToastKind.progress,
        ZodiannToastKind.saved,
      ]);
      c.dispose();
    });

    test('nothing is evicted: six terminal toasts, with progress among them, '
        'all stay in order', () {
      final c = ZodiannToastController();
      final shown = <ZodiannToastHandle>[
        c.show(_saved()),
        c.show(_preparing(0.1)),
        c.show(_canceled()),
        c.show(_error('1')),
        c.show(_error('2')),
        c.show(_saved()),
        c.show(_error('3')),
        c.show(_computing(0.3, onStop: () {})),
      ];
      expect(c.entries, hasLength(8));
      expect(shown.every((h) => h.isActive), isTrue);
      expect(
        c.entries.map((e) => e.id).toList(),
        [...c.entries.map((e) => e.id)]..sort(),
      );
      c.dispose();
    });

    test('a progress toast that fails keeps its position and touches no '
        'other entry', () {
      final c = ZodiannToastController();
      final a = c.show(_preparing(0.5));
      c.show(_saved());
      c.show(_canceled());
      c.show(_error('x'));
      final others = c.entries.skip(1).toList();
      final id = c.entries.first.id;
      a.update(_error('Export failed'));
      expect(c.entries.first.id, id);
      expect(c.entries.first.spec.kind, ZodiannToastKind.error);
      for (var i = 0; i < others.length; i++) {
        expect(identical(c.entries[i + 1], others[i]), isTrue);
      }
      c.dispose();
    });
  });

  group('dismissal (D9)', () {
    test('dismissByUser on a progress toast returns false and keeps it', () {
      final c = ZodiannToastController();
      c.show(_preparing(0.2));
      c.show(_computing(0.2, onStop: () {}));
      expect(c.dismissByUser(c.entries[0].id), isFalse);
      expect(c.dismissByUser(c.entries[1].id), isFalse);
      expect(c.entries, hasLength(2));
      c.dispose();
    });

    test('dismissByUser on a terminal toast removes it, calls onDismissed '
        'once and no action callback', () {
      final c = ZodiannToastController();
      var dismissed = 0;
      var shared = 0;
      c.show(_saved(onShare: () => shared++, onDismissed: () => dismissed++));
      expect(c.dismissByUser(c.entries.single.id), isTrue);
      expect(c.entries, isEmpty);
      expect((dismissed, shared), (1, 0));
      expect(c.dismissByUser(1), isFalse);
      expect(dismissed, 1);
      c.dispose();
    });

    test('the owner dismissing a handle does not call onDismissed', () {
      final c = ZodiannToastController();
      var dismissed = 0;
      final h = c.show(_canceled(onDismissed: () => dismissed++));
      h.dismiss();
      expect(dismissed, 0);
      c.dispose();
    });

    test('a throwing onDismissed is reported and leaves the controller '
        'consistent', () {
      final c = ZodiannToastController();
      final reported = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = old);
      c.show(_canceled(onDismissed: () => throw StateError('boom')));
      c.show(_error());
      expect(c.dismissByUser(c.entries.first.id), isTrue);
      expect(reported, hasLength(1));
      expect(reported.single.exception, isA<StateError>());
      expect(c.entries.single.spec.kind, ZodiannToastKind.error);
      c.dispose();
    });
  });

  group('actions fire once (D8)', () {
    test('a tap on an action that has since been replaced by another does '
        'nothing: a Stop tap must not fire Share', () {
      final c = ZodiannToastController();
      var stops = 0;
      var shares = 0;
      final h = c.show(_computing(0.5, onStop: () => stops++));
      final id = c.entries.single.id;
      final drawnKind = c.entries.single.spec.kind;
      final drawnLabel = c.entries.single.spec.actionLabel!;
      h.update(_saved(onShare: () => shares++));
      c.fireAction(id, kind: drawnKind, actionLabel: drawnLabel);
      expect((stops, shares), (0, 0));
      expect(
        c.entries.single.actionSpent,
        isFalse,
        reason: 'the new Share is still usable',
      );
      c.dispose();
    });

    test('rearmAction makes a used action usable again, for a Share whose '
        'sheet was cancelled', () {
      final c = ZodiannToastController();
      var shares = 0;
      final h = c.show(_saved(onShare: () => shares++));
      final id = c.entries.single.id;
      c.fireAction(id);
      expect(c.entries.single.actionSpent, isTrue);
      expect(h.rearmAction(), isTrue);
      expect(c.entries.single.actionSpent, isFalse);
      c.fireAction(id);
      expect(shares, 2);
      c.dispose();
      expect(h.rearmAction(), isFalse);
    });

    test('fireAction calls onAction once until the action is replaced', () {
      final c = ZodiannToastController();
      var shares = 0;
      c.show(_saved(onShare: () => shares++));
      final id = c.entries.single.id;
      expect(c.entries.single.actionSpent, isFalse);
      c.fireAction(id);
      c.fireAction(id);
      expect(shares, 1);
      expect(c.entries.single.actionSpent, isTrue);
      c.dispose();
    });

    test('Stop, a progress tick with a fresh closure, Stop: the first '
        'closure runs once and the second never', () {
      final c = ZodiannToastController();
      var first = 0;
      var second = 0;
      final h = c.show(_computing(0.1, onStop: () => first++));
      final id = c.entries.single.id;
      c.fireAction(id);
      h.update(_computing(0.5, onStop: () => second++));
      c.fireAction(id);
      expect((first, second), (1, 0));
      expect(c.entries.single.actionSpent, isTrue);
      c.dispose();
    });

    test('a changed kind or label, or a new action, re-arms; fireAction then '
        'calls the newest closure', () {
      final c = ZodiannToastController();
      var old = 0;
      var next = 0;
      final h = c.show(_computing(0.1, onStop: () => old++));
      final id = c.entries.single.id;
      c.fireAction(id);
      // A new label re-arms.
      h.update(_computing(0.2, onStop: () => next++, stopLabel: 'Cancel'));
      expect(c.entries.single.actionSpent, isFalse);
      c.fireAction(id);
      expect((old, next), (1, 1));
      // computing -> error (no action) -> computing re-arms.
      h.update(_error());
      expect(c.entries.single.actionSpent, isFalse);
      h.update(_computing(0.3, onStop: () => next++));
      expect(c.entries.single.actionSpent, isFalse);
      c.fireAction(id);
      expect(next, 2);
      // an action appearing where there was none
      final g = c.show(_error());
      final gid = c.entries.last.id;
      var shares = 0;
      g.update(_saved(onShare: () => shares++));
      c.fireAction(gid);
      expect(shares, 1);
      c.dispose();
    });

    test('fireAction does not otherwise change the entry', () {
      final c = ZodiannToastController();
      c.show(_computing(0.4, onStop: () {}));
      final before = c.entries.single;
      c.fireAction(before.id);
      final after = c.entries.single;
      expect(after.id, before.id);
      expect(identical(after.spec, before.spec), isTrue);
      c.dispose();
    });

    test('a throwing action is marked spent first, propagates once, and '
        'cannot fire twice', () {
      final c = ZodiannToastController();
      var calls = 0;
      c.show(
        _saved(
          onShare: () {
            calls++;
            throw StateError('boom');
          },
        ),
      );
      final id = c.entries.single.id;
      expect(() => c.fireAction(id), throwsStateError);
      expect(c.entries.single.actionSpent, isTrue);
      c.fireAction(id);
      expect(calls, 1);
      c.dispose();
    });

    test('fireAction for a toast with no action, or a gone one, does '
        'nothing', () {
      final c = ZodiannToastController();
      c.show(_error());
      c.fireAction(c.entries.single.id);
      c.fireAction(999);
      expect(c.entries, hasLength(1));
      c.dispose();
    });
  });

  group('no timers (D5)', () {
    // `testWidgets` runs its body in the test binding's fake clock, so a Timer
    // created by the controller here would fire on `pump(duration)`.
    testWidgets('a toast of every kind is still there after an hour and '
        'nothing notified after the last mutation', (tester) async {
      final m = _make();
      final c = m.controller;
      c.show(_preparing(0.2));
      c.show(_saved());
      c.show(_canceled());
      c.show(_error());
      final seen = m.notifications[0];
      await tester.pump(const Duration(hours: 1));
      expect(c.entries, hasLength(4));
      expect(m.notifications[0], seen);
      expect(tester.hasRunningAnimations, isFalse);
      c.dispose();
    });
  });

  group('dispose', () {
    test('show, update, dismiss and the host entry points after dispose '
        'throw nothing and notify nothing', () {
      final m = _make();
      final c = m.controller;
      final h = c.show(_preparing(0.2));
      c.dispose();
      final seen = m.notifications[0];
      expect(h.isActive, isFalse);
      expect(h.update(_error()), isFalse);
      expect(h.dismiss(), isFalse);
      final late = c.show(_error());
      expect(late.isActive, isFalse);
      expect(c.dismissByUser(1), isFalse);
      c.fireAction(1);
      expect(c.entries, isEmpty);
      expect(m.notifications[0], seen);
    });
  });

  group('reentrancy', () {
    test('a listener that dismisses a handle while being notified does not '
        'corrupt the list', () {
      final c = ZodiannToastController();
      final a = c.show(_preparing(0.1));
      c.show(_error());
      var once = true;
      c.addListener(() {
        if (once) {
          once = false;
          a.dismiss();
        }
      });
      c.show(_saved());
      expect(c.entries.map((e) => e.spec.kind), [
        ZodiannToastKind.error,
        ZodiannToastKind.saved,
      ]);
      c.dispose();
    });
  });
}
