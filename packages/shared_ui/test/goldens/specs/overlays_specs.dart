// ZOD-UI-015: golden specs of the overlay components: toast, toast host and
// dialog.
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/golden_harness.dart';

final GoldenSpec toastSpec = GoldenSpec(
  component: 'ZodiannToast',
  covers: const ['ZodiannToast'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(420, 360),
      build: (combo, copy) => SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ZodiannToast(
              kind: ZodiannToastKind.progress,
              message: copy.l10n.crossingsComputingToast(40),
              progress: 0.4,
              actionLabel: copy.l10n.crossingsStop,
              onAction: () {},
            ),
            const SizedBox(height: 12),
            ZodiannToast(
              kind: ZodiannToastKind.saved,
              message: copy.pick('Saved to this device.', 'נשמר במכשיר.'),
              actionLabel: copy.pick('Share', 'שיתוף'),
              onAction: () {},
              dismissLabel: copy.l10n.toastDismiss,
              onDismiss: () {},
            ),
            const SizedBox(height: 12),
            ZodiannToast(
              kind: ZodiannToastKind.canceled,
              message: copy.l10n.crossingsCanceled,
              dismissLabel: copy.l10n.toastDismiss,
              onDismiss: () {},
            ),
            const SizedBox(height: 12),
            ZodiannToast(
              kind: ZodiannToastKind.error,
              message: copy.l10n.crossingsFailed,
              dismissLabel: copy.l10n.toastDismiss,
              onDismiss: () {},
            ),
          ],
        ),
      ),
    ),
  ],
);

/// Owns a controller that shows one toast after the first frame.
class _HostCase extends StatefulWidget {
  const _HostCase({required this.message, required this.dismissLabel});

  final String message;
  final String dismissLabel;

  @override
  State<_HostCase> createState() => _HostCaseState();
}

class _HostCaseState extends State<_HostCase> {
  final ZodiannToastController _controller = ZodiannToastController();

  @override
  void initState() {
    super.initState();
    _controller.show(
      ZodiannToastSpec.canceled(
        message: widget.message,
        dismissLabel: widget.dismissLabel,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ZodiannToastHost(controller: _controller, child: const SizedBox.expand());
}

final GoldenSpec toastHostSpec = GoldenSpec(
  component: 'ZodiannToastHost',
  covers: const ['ZodiannToastHost'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(420, 260),
      build: (combo, copy) => SizedBox(
        width: 420,
        height: 260,
        child: _HostCase(
          message: copy.l10n.crossingsCanceled,
          dismissLabel: copy.l10n.toastDismiss,
        ),
      ),
    ),
  ],
);

Widget _dialog(GoldenCopy copy) => Builder(
  builder: (context) => SizedBox(
    width: 420,
    height: 260,
    child: Stack(
      children: [
        ColoredBox(
          color: Theme.of(context).extension<ZodiannSurfaces>()!.scrim,
          child: const SizedBox.expand(),
        ),
        Center(
          child: ZodiannDialog(
            title: copy.pick('Delete this square?', 'למחוק את הריבוע?'),
            message: copy.pick(
              'This cannot be undone.',
              'אי אפשר לבטל את הפעולה.',
            ),
            actions: [
              ZodiannButton(
                label: copy.cancel,
                variant: ZodiannButtonVariant.quiet,
                onPressed: () {},
              ),
              ZodiannButton(
                label: copy.delete,
                variant: ZodiannButtonVariant.dangerSolid,
                icon: const ZodiannIcon(ZodiannIcons.trash),
                onPressed: () {},
              ),
            ],
          ),
        ),
      ],
    ),
  ),
);

final GoldenSpec dialogSpec = GoldenSpec(
  component: 'ZodiannDialog',
  covers: const ['ZodiannDialog'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(440, 280),
      build: (combo, copy) => _dialog(copy),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(440, 280),
      focusFirst: true,
      build: (combo, copy) => _dialog(copy),
    ),
  ],
);

/// The overlay components' specs.
final List<GoldenSpec> overlaysSpecs = [toastSpec, toastHostSpec, dialogSpec];
