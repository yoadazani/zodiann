// ZOD-UI-015: golden specs of the navigation components: the drawer and the
// top bar.
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/golden_harness.dart';

Widget _drawer(GoldenCopy copy) {
  final l = copy.l10n;
  ZodiannDrawerItem item(
    ZodiannIconData icon,
    String name,
    String description, {
    bool selected = false,
  }) => ZodiannDrawerItem(
    icon: icon,
    name: name,
    description: description,
    selected: selected,
    onTap: () {},
  );
  return SizedBox(
    width: 390,
    height: 640,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: SizedBox(
        width: ZodiannDrawer.widthFor(390),
        height: 640,
        child: ZodiannDrawer(
          wordmark: l.appTitle,
          groups: [
            ZodiannDrawerGroup(
              label: l.drawerGroupAnalysis,
              items: [
                item(
                  ZodiannIcons.wheel,
                  l.screenWheelTitle,
                  l.drawerDescWheel,
                  selected: true,
                ),
                item(
                  ZodiannIcons.grid,
                  l.screenSquareTitle,
                  l.drawerDescSquare,
                ),
              ],
            ),
            ZodiannDrawerGroup(
              label: l.drawerGroupLibrary,
              items: [
                item(
                  ZodiannIcons.folder,
                  l.screenSavedTitle,
                  l.drawerDescSaved,
                ),
                item(
                  ZodiannIcons.sliders,
                  l.screenSettingsTitle,
                  l.drawerDescSettings,
                ),
                item(ZodiannIcons.book, l.screenAboutTitle, l.drawerDescAbout),
              ],
            ),
          ],
          closeLabel: l.closeMenu,
          onClose: () {},
          versionLabel: l.drawerVersion('1.0.0'),
          offlineLabel: l.drawerOffline,
        ),
      ),
    ),
  );
}

final GoldenSpec drawerSpec = GoldenSpec(
  component: 'ZodiannDrawer',
  covers: const ['ZodiannDrawer'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(390, 640),
      build: (combo, copy) => _drawer(copy),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(390, 640),
      focusFirst: true,
      build: (combo, copy) => _drawer(copy),
    ),
  ],
);

Widget _topBar(GoldenCopy copy) {
  final bar = ZodiannTopBar(
    title: copy.l10n.screenWheelTitle,
    subtitle: copy.l10n.screenWheelSubtitle,
    menuLabel: copy.l10n.openMenu,
    onMenuPressed: () {},
    actions: [
      ZodiannTopBarAction(
        icon: ZodiannIcons.save,
        label: copy.l10n.actionSave,
        onPressed: () {},
      ),
      ZodiannTopBarAction(
        icon: ZodiannIcons.download,
        label: copy.l10n.actionExportXlsx,
        variant: ZodiannButtonVariant.primary,
        onPressed: () {},
      ),
    ],
  );
  return SizedBox(width: 720, height: bar.preferredSize.height, child: bar);
}

final GoldenSpec topBarSpec = GoldenSpec(
  component: 'ZodiannTopBar',
  covers: const ['ZodiannTopBar'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(760, 120),
      build: (combo, copy) => _topBar(copy),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(760, 120),
      focusFirst: true,
      build: (combo, copy) => _topBar(copy),
    ),
  ],
);

/// The navigation components' specs.
final List<GoldenSpec> navigationSpecs = [drawerSpec, topBarSpec];
