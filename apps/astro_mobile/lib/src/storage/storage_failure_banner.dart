import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart';

import 'storage_failure.dart';

/// The body of every screen (ZOD-NFR-014; NFR-R1): [child] under a red banner
/// when local storage is blocked, full or unusable, and under nothing
/// otherwise. It must sit inside the `Scaffold` body, so the inherited
/// `MediaQuery` top padding already includes the top bar.
///
/// The shape is the same in both states (a column whose first slot is empty or
/// the banner, then [child] in an `Expanded`), so [child] keeps its element
/// and its state when a failure appears mid-session. With no banner [child]
/// gets the unchanged `MediaQuery` and scrolls behind the bar as before; with
/// one, the banner takes the bar's inset and [child] starts below it with the
/// top padding removed.
///
/// The banner takes at most half the screen height and scrolls beyond that.
///
/// The banner stays for the session: a later successful write does not clear
/// it (see [storageBannerProvider]).
/// The most of the screen the banner may take; beyond it the banner scrolls, so a
/// large text scale on a short screen never overflows or starves the screen.
const double _maxHeightFraction = 0.5;

class StorageFailureBanner extends ConsumerWidget {
  const StorageFailureBanner({super.key, required this.child});

  /// The screen.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(storageBannerProvider);
    final Widget slot;
    if (kind == null) {
      slot = const SizedBox.shrink();
    } else {
      final l10n = ZodiannLocalizations.of(context);
      final gutter = ZodiannLayout.of(context).gutter;
      slot = ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * _maxHeightFraction,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              gutter,
              MediaQuery.paddingOf(context).top + ZodiannSpace.s2,
              gutter,
              ZodiannSpace.s2,
            ),
            child: ZodiannBanner(
              variant: ZodiannBannerVariant.danger,
              icon: ZodiannIcons.alert,
              message: switch (kind) {
                StorageBannerKind.unavailable => l10n.storageUnavailableBanner,
                StorageBannerKind.full => l10n.storageFullBanner,
              },
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        slot,
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: kind != null,
            child: child,
          ),
        ),
      ],
    );
  }
}
