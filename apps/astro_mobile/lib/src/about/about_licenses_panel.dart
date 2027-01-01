import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'about_licenses.dart';

/// The About screen's "Open-source licenses" panel (ZOD-ABT-007; kit
/// `about.html` lines 20 and 78 to 79): a panel head over a wrapping row of
/// neutral tags, one per [kAboutLicenses] entry, then the Swiss Ephemeris
/// attribution sentence.
///
/// Each tag reads `Name · LICENSE` (plan D1): the licence is on the tag so it
/// can be checked. The tags are proper names, left to right in both languages
/// and never translated; nothing here is tappable (the app has no network and
/// the kit has no link).
class AboutLicensesPanel extends StatelessWidget {
  /// The panel.
  const AboutLicensesPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;

    return ZodiannPanel(
      head: ZodiannPanelHead(title: l.aboutLicensesTitle),
      // The kit's `.lic { padding: var(--s5) }`, also on a phone.
      bodyPadding: const EdgeInsets.all(ZodiannSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The kit's `.lic { display: flex; flex-wrap: wrap; gap: s2 }`.
          Wrap(
            key: const ValueKey('licenses-chips'),
            spacing: ZodiannSpace.s2,
            runSpacing: ZodiannSpace.s2,
            children: [
              for (final item in kAboutLicenses)
                // The kit's `tag neutral ltr`.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: ZodiannTag(
                    variant: ZodiannTagVariant.neutral,
                    label: item.label,
                  ),
                ),
            ],
          ),
          const SizedBox(height: ZodiannSpace.s4),
          Text(
            BidiIsolate.latinRuns(context, l.aboutLicensesSwissNote),
            style: styles.small.copyWith(color: surfaces.text2),
          ),
        ],
      ),
    );
  }
}
