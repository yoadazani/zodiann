import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'about_gann_panel.dart';
import 'about_hero.dart';
import 'about_licenses_panel.dart';
import 'about_method_panel.dart';
import 'about_note.dart';
import 'about_sources_panel.dart';
import 'build_date.dart';

/// The About screen (ZOD-ABT-001; MASTER §9, `screens/05-*`).
///
/// For now it holds the [AboutHero], the Computation sources panel
/// (ZOD-ABT-002), the Method settings panel (ZOD-ABT-003), the Gann method
/// panel (ZOD-ABT-004), the Not advice notice (ZOD-ABT-005), the Privacy block
/// (ZOD-ABT-006) and the Open-source licenses panel (ZOD-ABT-007), in one
/// column; the kit's two-column desktop grid is not built yet. The
/// screen draws no title: the top bar does (`screenAboutTitle`). The page
/// frame is the Settings screen's: content at most 1180 wide, centred, with
/// the layout's gutter, below the top bar.
class AboutScreen extends StatelessWidget {
  /// The screen.
  const AboutScreen({super.key});

  // The kit's `.content { max-width: 1180px }` for this page, as Settings.
  static const double _maxWidth = 1180;

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final padding = MediaQuery.paddingOf(context);
    final layout = ZodiannLayout.of(context);
    final phone = layout == ZodiannLayout.phone;

    // The system's side and bottom insets stay clear outside the content box;
    // the top inset is the top bar's height, kept inside it so the page
    // starts below the bar (as Settings does).
    return SizedBox.expand(
      child: SingleChildScrollView(
        child: Padding(
          key: const ValueKey('about-page'),
          padding: padding.copyWith(top: 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  layout.gutter,
                  padding.top + (phone ? ZodiannSpace.s3 : ZodiannSpace.s6),
                  layout.gutter,
                  ZodiannSpace.s6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AboutHero(buildDate: appBuildDate),
                    // The kit's `gap: var(--s5)` between the blocks.
                    const SizedBox(height: ZodiannSpace.s5),
                    const AboutSourcesPanel(),
                    const SizedBox(height: ZodiannSpace.s5),
                    const AboutMethodPanel(),
                    const SizedBox(height: ZodiannSpace.s5),
                    const AboutGannPanel(),
                    const SizedBox(height: ZodiannSpace.s5),
                    AboutNote(
                      icon: ZodiannIcons.alert,
                      title: l.aboutNotAdviceTitle,
                      text: BidiIsolate.latinRuns(
                        context,
                        l.aboutNotAdviceText,
                      ),
                    ),
                    const SizedBox(height: ZodiannSpace.s5),
                    AboutNote(
                      icon: ZodiannIcons.shield,
                      title: l.aboutPrivacyTitle,
                      text: l.aboutPrivacyText,
                    ),
                    const SizedBox(height: ZodiannSpace.s5),
                    const AboutLicensesPanel(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
