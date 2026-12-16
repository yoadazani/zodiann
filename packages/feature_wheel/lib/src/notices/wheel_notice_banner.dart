import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannBanner,
        ZodiannBannerVariant,
        ZodiannIcons,
        ZodiannLocalizations;

import '../time/wheel_time_format.dart';
import 'wheel_notice.dart';

/// The neutral banner for a [WheelNotice] (ZOD-NFR-017; MASTER.md section 10):
/// the `alert` icon and the localized message. The range message names the
/// supported range's ends as [zone]'s wall clock, through the same function
/// as the time field's error.
class WheelNoticeBanner extends StatelessWidget {
  /// A banner for [notice].
  const WheelNoticeBanner({
    super.key,
    required this.notice,
    required this.zone,
  });

  /// What to say.
  final WheelNotice notice;

  /// The zone the range's ends are shown in.
  final LocalTimeZone zone;

  @override
  Widget build(BuildContext context) {
    final l10n = ZodiannLocalizations.of(context);
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    final message = switch (notice) {
      WheelOutsideSupportedNotice() => wheelRangeMessage(
        l10n,
        zone,
        hebrew: hebrew,
      ),
      WheelDataUnavailableNotice() => l10n.rangeDataUnavailable,
      WheelDeltaTForecastNotice() => l10n.deltaTForecastBanner,
    };
    return ZodiannBanner(
      variant: ZodiannBannerVariant.neutral,
      icon: ZodiannIcons.alert,
      message: message,
    );
  }
}
