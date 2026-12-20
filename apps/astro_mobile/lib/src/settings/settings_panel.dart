import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A Settings panel: a `ZodiannPanel` with a head titled [title] and a body
/// of [children] (rows and blocks) with a `line-soft` hairline between them,
/// none after the last (kit `.set-row:last-child { border-bottom: 0 }`).
///
/// The body has no padding of its own: rows and blocks carry theirs. A panel
/// with no children shows its head only, until its task fills it.
class SettingsPanel extends StatelessWidget {
  /// A panel titled [title] around [children].
  const SettingsPanel({super.key, required this.title, required this.children});

  /// The head's title.
  final String title;

  /// The rows and blocks, in order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    return ZodiannPanel(
      head: ZodiannPanelHead(title: title),
      bodyPadding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              SizedBox(
                key: ValueKey('settings-panel-rule-$i'),
                height: ZodiannSize.hairline,
                child: ColoredBox(color: s.lineSoft),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}
