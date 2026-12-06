// ZOD-WHL-014 acceptance criterion 2 (the readout half): changing the field
// updates what the "under the pointer" readout shows, through the same
// positions the wheel's markers use (WHL-025 mounts the readout on the screen;
// here it is fed by the same functions under one provider scope).
import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';
import '../support/time_harness.dart';

/// A readout over the positions the screen computes for the state's moment.
class _FedReadout extends ConsumerWidget {
  const _FedReadout(this.port);

  final FakePort port;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = ref.watch(wheelStateProvider.select((s) => s.moment));
    return UnderPointerReadout(
      longitudes: wheelLongitudes(computeWheelPositions(port, moment)),
    );
  }
}

void main() {
  testWidgets('submitting a new time changes the readout', (tester) async {
    final port = FakePort();
    await pumpTimePanel(
      tester,
      wrap: (panel) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [panel, _FedReadout(port)],
      ),
    );
    // FakePort puts the Sun at the days since 2026-01-01: 312.42° for the
    // harness moment. Put the pointer there.
    containerOf(tester)
        .read(wheelStateProvider.notifier)
        .setPointerLongitude(312.4);
    await tester.pump();
    // A real chip carries ValueKey(body); the empty readout holds an
    // invisible placeholder without one.
    expect(find.byKey(const ValueKey(Body.sun)), findsOneWidget);

    await submitTime(tester, '15/11/2026 12:00');
    await tester.pump();

    // Six days on, the Sun is at 318.4°, outside the 3° orb of the pointer.
    expect(find.byKey(const ValueKey(Body.sun)), findsNothing);
  });
}
