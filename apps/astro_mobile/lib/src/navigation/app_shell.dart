import 'dart:async' show unawaited;

import 'package:flutter/semantics.dart' show FocusSemanticEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ImageExportFormat;
import 'package:shared_ui/shared_ui.dart';

import '../app_version.dart';
import '../export/export_controller.dart';
import '../export/image/export_theme_dialog.dart';
import '../export/image/image_export_renderer.dart' show ImageExportTarget;
import '../storage/storage_failure_banner.dart';
import '../toast/toast.dart';
import 'active_route.dart';
import 'app_route.dart';
import 'warm_link.dart';

/// The shell every screen renders in (ZOD-NAV-001): the sticky top bar over
/// [child], with the body extending behind it so content scrolls beneath the
/// bar's blur. Scroll views pick up the bar's height from the inherited
/// `MediaQuery` top padding; one with its own `padding` must add
/// `MediaQuery.paddingOf(context).top` itself.
///
/// The shell maps [route] to its title, subtitle and actions; the bar itself
/// knows nothing about routes. The Square's Save action is disabled until its
/// task wires it (product-owner decision, Option B). Export runs the Excel
/// export (ZOD-XLS-010): it is enabled on the Square route and non-interactive
/// while an export runs (EX-6); see [exportControllerProvider].
///
/// The hamburger opens the navigation drawer (ZOD-NAV-002): an overlay route
/// on the root navigator (`showZodiannDrawer`), never part of this layout.
/// Its items navigate and close it, and the panel closes on an incoming warm
/// deep link (ZOD-NAV-003); see [_DrawerPanel].
///
/// The body is wrapped in `StorageFailureBanner` (ZOD-NFR-014): a red banner
/// under the bar on every screen when local storage fails, with the screen
/// below it and the bar's inset moved from the screen to the banner. With no
/// failure the screen gets the unchanged `MediaQuery`.
///
/// The shell tracks whether the drawer is open, for the hamburger's spoken
/// state, and gives the hamburger the focus back every time the drawer closes
/// (NAV-6, ZOD-NAV-004).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.route, required this.child});

  /// The active screen.
  final AppRoute route;

  /// The screen.
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final FocusNode _menuFocus = FocusNode(debugLabel: 'hamburger');
  bool _drawerOpen = false;

  /// Counts openings, so only the latest one acts when its drawer closes.
  int _opening = 0;

  @override
  void dispose() {
    _menuFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final l = ZodiannLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final exporting = ref.watch(exportControllerProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(ZodiannTopBar.heightFor(width)),
        child: ZodiannTopBar(
          title: route.title(l),
          subtitle: route.subtitle(l),
          menuLabel: l.openMenu,
          onMenuPressed: _openDrawer,
          menuExpanded: _drawerOpen,
          menuStateLabel: _drawerOpen ? l.menuExpanded : l.menuCollapsed,
          menuFocusNode: _menuFocus,
          actions: switch (route) {
            AppRoute.square => [
              ZodiannTopBarAction(
                icon: ZodiannIcons.save,
                label: l.actionSave,
                onPressed: null,
              ),
              ZodiannTopBarAction(
                icon: ZodiannIcons.download,
                label: l.actionExportXlsx,
                variant: ZodiannButtonVariant.primary,
                // The action opens a menu: the Excel workbook, then the image
                // formats (ZOD-XLS-015); every item is off while an export
                // runs, which disables the action itself.
                onPressed: null,
                menuHint: l.actionExportMenuHint,
                menu: [
                  ZodiannTopBarMenuItem(
                    label: BidiIsolate.latinRuns(
                      context,
                      l.actionExportMenuXlsx,
                    ),
                    onPressed: exporting
                        ? null
                        : () => unawaited(
                            ref.read(exportControllerProvider.notifier).run(l),
                          ),
                  ),
                  ..._imageMenuItems(
                    context,
                    l,
                    ImageExportTarget.square,
                    exporting,
                  ),
                ],
              ),
            ],
            AppRoute.wheel => [
              ZodiannTopBarAction(
                icon: ZodiannIcons.download,
                label: l.actionExport,
                variant: ZodiannButtonVariant.primary,
                // A menu of image formats (ZOD-XLS-015); both items are off
                // while an export runs, which disables the action itself.
                onPressed: null,
                menuHint: l.actionExportMenuHint,
                menu: _imageMenuItems(
                  context,
                  l,
                  ImageExportTarget.wheel,
                  exporting,
                ),
              ),
            ],
            AppRoute.saved || AppRoute.settings || AppRoute.about => const [],
          },
        ),
      ),
      body: ToastLayer(child: StorageFailureBanner(child: widget.child)),
    );
  }

  /// The two image items of an Export menu (ZOD-XLS-015): each asks which
  /// theme the image is drawn in, then exports the main panel of [target].
  List<ZodiannTopBarMenuItem> _imageMenuItems(
    BuildContext context,
    ZodiannLocalizations l,
    ImageExportTarget target,
    bool exporting,
  ) => [
    ZodiannTopBarMenuItem(
      label: BidiIsolate.latinRuns(context, l.actionExportMenuImagePng),
      onPressed: exporting
          ? null
          : () => unawaited(_exportImage(l, target, ImageExportFormat.png)),
    ),
    ZodiannTopBarMenuItem(
      label: BidiIsolate.latinRuns(context, l.actionExportMenuPdf),
      onPressed: exporting
          ? null
          : () => unawaited(_exportImage(l, target, ImageExportFormat.pdf)),
    ),
  ];

  Future<void> _exportImage(
    ZodiannLocalizations l,
    ImageExportTarget target,
    ImageExportFormat format,
  ) async {
    final controller = ref.read(exportControllerProvider.notifier);
    final theme = await showExportThemeDialog(context);
    if (theme == null || !mounted) return;
    await controller.runImage(l, target, theme, format);
  }

  /// Opens the drawer. Its panel resolves the localizations and the active
  /// route inside itself, so a locale change or a screen change while it is
  /// open updates it; only the router is captured.
  Future<void> _openDrawer() async {
    final router = GoRouter.of(context);
    final closed = showZodiannDrawer(
      context,
      builder: (_) => _DrawerPanel(router: router),
    );
    // Only the latest call acts on the close: a drawer replaced while it was
    // closing must not take the focus from the new one.
    final opening = ++_opening;
    setState(() => _drawerOpen = true);
    await closed;
    if (!mounted || opening != _opening) return;
    setState(() => _drawerOpen = false);
    _menuFocus.requestFocus();
    // The screen reader is asked once the collapsed state has been drawn.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || opening != _opening) return;
    _menuFocus.context?.findRenderObject()?.sendSemanticsEvent(
      const FocusSemanticEvent(),
    );
  }
}

/// The drawer panel (ZOD-NAV-003). An item tap closes the drawer and then
/// navigates, unless the item is the screen already shown. The active mark
/// follows `activeRouteProvider`, never the route the drawer opened on.
///
/// The panel closes itself on every incoming warm platform link (valid,
/// same-screen or malformed: product-owner decision P4) through
/// `warmLinkProvider`, and on nothing internal: not `GoRouter.refresh()`, a
/// `refreshListenable`, a theme or a locale change. Both the close and the
/// tap are ignored once the drawer route is no longer active (it is already
/// leaving), so a second pop never removes the shell page.
class _DrawerPanel extends ConsumerStatefulWidget {
  const _DrawerPanel({required this.router});

  final GoRouter router;

  @override
  ConsumerState<_DrawerPanel> createState() => _DrawerPanelState();
}

class _DrawerPanelState extends ConsumerState<_DrawerPanel> {
  late final WarmLinkEvents _warmLinks;

  @override
  void initState() {
    super.initState();
    _warmLinks = ref.read(warmLinkProvider)..addListener(_closeOnWarmLink);
  }

  @override
  void dispose() {
    _warmLinks.removeListener(_closeOnWarmLink);
    super.dispose();
  }

  bool get _routeIsActive => ModalRoute.of(context)?.isActive == true;

  void _closeOnWarmLink() {
    if (_routeIsActive) Navigator.of(context).pop();
  }

  void _open(AppRoute target) {
    if (!_routeIsActive) return;
    final current = ref.read(activeRouteProvider);
    Navigator.of(context).pop();
    if (target != current) widget.router.go(target.path);
  }

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final active = ref.watch(activeRouteProvider);
    ZodiannDrawerItem item(AppRoute r) => ZodiannDrawerItem(
      icon: r.drawerIcon,
      name: r.title(l),
      description: r.drawerDescription(l),
      selected: r == active,
      onTap: () => _open(r),
    );
    return ZodiannDrawer(
      wordmark: l.appTitle,
      groups: [
        ZodiannDrawerGroup(
          label: l.drawerGroupAnalysis,
          items: [
            for (final r in AppRoute.values)
              if (r.drawerGroup == AppRouteDrawerGroup.analysis) item(r),
          ],
        ),
        ZodiannDrawerGroup(
          label: l.drawerGroupLibrary,
          items: [
            for (final r in AppRoute.values)
              if (r.drawerGroup == AppRouteDrawerGroup.library) item(r),
          ],
        ),
      ],
      closeLabel: l.closeMenu,
      onClose: () => Navigator.of(context).maybePop(),
      versionLabel: l.drawerVersion(BidiIsolate.ltr(context, appVersion)),
      offlineLabel: l.drawerOffline,
    );
  }
}

/// The drawer's two groups (D17).
enum AppRouteDrawerGroup { analysis, library }

/// Each screen's drawer presentation.
extension AppRouteDrawer on AppRoute {
  /// The group the item sits in: the two instruments, then the supporting
  /// screens.
  AppRouteDrawerGroup get drawerGroup => switch (this) {
    AppRoute.wheel || AppRoute.square => AppRouteDrawerGroup.analysis,
    AppRoute.saved ||
    AppRoute.settings ||
    AppRoute.about => AppRouteDrawerGroup.library,
  };

  /// The item's icon.
  ZodiannIconData get drawerIcon => switch (this) {
    AppRoute.wheel => ZodiannIcons.wheel,
    AppRoute.square => ZodiannIcons.grid,
    AppRoute.saved => ZodiannIcons.folder,
    AppRoute.settings => ZodiannIcons.sliders,
    AppRoute.about => ZodiannIcons.info,
  };

  /// The item's short description (NAV-3).
  String drawerDescription(ZodiannLocalizations l) => switch (this) {
    AppRoute.wheel => l.drawerDescWheel,
    AppRoute.square => l.drawerDescSquare,
    AppRoute.saved => l.drawerDescSaved,
    AppRoute.settings => l.drawerDescSettings,
    AppRoute.about => l.drawerDescAbout,
  };
}

/// Each screen's top-bar copy.
extension AppRouteCopy on AppRoute {
  /// The top-bar title.
  String title(ZodiannLocalizations l) => switch (this) {
    AppRoute.wheel => l.screenWheelTitle,
    AppRoute.square => l.screenSquareTitle,
    AppRoute.saved => l.screenSavedTitle,
    AppRoute.settings => l.screenSettingsTitle,
    AppRoute.about => l.screenAboutTitle,
  };

  /// The top-bar subtitle.
  String subtitle(ZodiannLocalizations l) => switch (this) {
    AppRoute.wheel => l.screenWheelSubtitle,
    AppRoute.square => l.screenSquareSubtitle,
    AppRoute.saved => l.screenSavedSubtitle,
    AppRoute.settings => l.screenSettingsSubtitle,
    AppRoute.about => l.screenAboutSubtitle,
  };
}
