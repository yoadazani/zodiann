// ZOD-UI-015: golden specs of the display components.
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/golden_harness.dart';

final GoldenSpec bannerSpec = GoldenSpec(
  component: 'ZodiannBanner',
  covers: const ['ZodiannBanner'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(360, 280),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 320,
            child: ZodiannBanner(
              variant: ZodiannBannerVariant.neutral,
              icon: ZodiannIcons.info,
              message: copy.l10n.deltaTForecastBanner,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 320,
            child: ZodiannBanner(
              variant: ZodiannBannerVariant.danger,
              icon: ZodiannIcons.alert,
              message: copy.l10n.storageUnavailableBanner,
            ),
          ),
        ],
      ),
    ),
  ],
);

/// The display components' specs, in the order they were added.
final List<GoldenSpec> displaySpecs = [bannerSpec];
