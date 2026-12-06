import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProviderContainer make() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  double read(ProviderContainer c) =>
      c.read(wheelStateProvider).pointerLongitude;

  void set(ProviderContainer c, double v) =>
      c.read(wheelStateProvider.notifier).setPointerLongitude(v);

  test('the pointer starts at 0°', () {
    expect(read(make()), 0);
  });

  test('longitudes are normalised into [0, 360)', () {
    final c = make();
    set(c, -10);
    expect(read(c), 350);
    set(c, 360);
    expect(read(c), 0);
    set(c, 725);
    expect(read(c), 5);
    set(c, -1e-15);
    expect(read(c), 0, reason: 'never 360');
  });

  test('a change notifies, the same value does not', () {
    final c = make();
    var notified = 0;
    c.listen(wheelStateProvider, (_, _) => notified++);
    set(c, 42);
    expect(notified, 1);
    set(c, 42);
    expect(notified, 1);
    set(c, 402);
    expect(notified, 1, reason: '402 normalises to 42');
  });

  test('NaN and infinity throw and leave the state unchanged', () {
    final c = make();
    set(c, 42);
    expect(() => set(c, double.nan), throwsArgumentError);
    expect(() => set(c, double.infinity), throwsArgumentError);
    expect(read(c), 42);
  });

  test('WheelState has value equality', () {
    expect(
      const WheelState(pointerLongitude: 3),
      const WheelState(pointerLongitude: 3),
    );
    expect(
      const WheelState(pointerLongitude: 3).hashCode,
      const WheelState(pointerLongitude: 3).hashCode,
    );
    expect(const WheelState(pointerLongitude: 3), isNot(const WheelState()));
  });

  group('drag mode (ZOD-WHL-010)', () {
    WheelDragMode mode(ProviderContainer c) =>
        c.read(wheelStateProvider).dragMode;

    test('starts in rotate-wheel mode', () {
      expect(mode(make()), WheelDragMode.rotateWheel);
    });

    test('setDragMode changes the mode and leaves the pointer alone', () {
      final c = make();
      set(c, 77);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      expect(mode(c), WheelDragMode.changeDate);
      expect(read(c), 77);
    });

    test('setPointerLongitude leaves the mode alone', () {
      final c = make();
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      set(c, 10);
      expect(mode(c), WheelDragMode.changeDate);
    });

    test('setting the same mode does not notify', () {
      final c = make();
      var calls = 0;
      c.listen(wheelStateProvider, (_, _) => calls++);
      c
          .read(wheelStateProvider.notifier)
          .setDragMode(WheelDragMode.rotateWheel);
      expect(calls, 0);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      expect(calls, 1);
    });

    test('equal fields give equal states and hash codes', () {
      const a = WheelState(dragMode: WheelDragMode.changeDate);
      const b = WheelState(dragMode: WheelDragMode.changeDate);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const WheelState()));
    });
  });
}
