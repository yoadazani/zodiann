import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens/zodiann_dimensions.dart';
import 'zodiann_toast.dart';
import 'zodiann_toast_controller.dart';

/// Draws [controller]'s toasts bottom-centre above [child] (ZOD-UI-011 D1).
///
/// The toasts are a layer above the child, never part of its layout: the child
/// gets exactly the constraints it would get without the host, so a toast
/// cannot push or resize a screen, and a tap on the empty space around the
/// toasts reaches the page beneath. The layer sits 16 above the bottom safe
/// area (and above the on-screen keyboard when nothing above the host already
/// resizes for it), is centred, and is at most [ZodiannSize.toastMaxWidth]
/// wide, so it does not stretch across a tablet.
///
/// Toasts stack bottom-up in the order they were shown: the newest is nearest
/// the bottom edge and an update keeps its toast's place. When the stack is
/// taller than half the host's height it scrolls inside that height, and
/// showing a new toast scrolls the newest into view (an update or a dismissal
/// does not move it). There is no entrance or exit animation (MASTER §12).
///
/// A tap on a saved, canceled or error toast dismisses it, and so does a swipe
/// toward the physical left in left-to-right and the physical right in
/// right-to-left (a progress toast ignores both); Stop and Share
/// deliver once (see [ZodiannToastController.fireAction]). A progress toast
/// is announced to a screen reader once, when it appears; a result is a live
/// region, which the toast itself marks.
class ZodiannToastHost extends StatefulWidget {
  /// A host for [controller] over [child].
  const ZodiannToastHost({
    super.key,
    required this.controller,
    required this.child,
  });

  /// The toasts to draw.
  final ZodiannToastController controller;

  /// The page the toasts sit above.
  final Widget child;

  @override
  State<ZodiannToastHost> createState() => _ZodiannToastHostState();
}

class _ZodiannToastHostState extends State<ZodiannToastHost>
    with WidgetsBindingObserver {
  final ScrollController _scroll = ScrollController();

  /// Ids already seen, so only a toast's first appearance is announced.
  final Set<int> _seen = {};
  int _count = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _seen.addAll(widget.controller.entries.map((e) => e.id));
    _count = widget.controller.entries.length;
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(ZodiannToastHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _seen
        ..clear()
        ..addAll(widget.controller.entries.map((e) => e.id));
      _count = widget.controller.entries.length;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_changed);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    // The keyboard may open without the body's MediaQuery changing (a Scaffold
    // removes it), and the stack moves with it.
    if (mounted) setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    final entries = widget.controller.entries;
    for (final e in entries) {
      if (_seen.add(e.id) && e.spec.kind == ZodiannToastKind.progress) {
        _announce(e.spec.message);
      }
    }
    _seen.retainWhere((id) => entries.any((e) => e.id == id));
    final added = entries.length > _count;
    _count = entries.length;
    // Offset 0 is the bottom edge of the reversed list, so the jump is valid
    // before the new toast is laid out and the newest shows in the same frame.
    if (added && _scroll.hasClients && _scroll.position.pixels != 0) {
      _scroll.jumpTo(0);
    }
    setState(() {});
  }

  void _announce(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.controller.entries;
    return Stack(
      // The child gets the parent's constraints unchanged, tight or loose.
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (entries.isNotEmpty)
          Positioned.fill(child: _layer(context, entries)),
      ],
    );
  }

  Widget _layer(BuildContext context, List<ZodiannToastEntry> entries) {
    final media = MediaQuery.of(context);
    // The raw view inset, not [media]'s: a Scaffold removes the keyboard from the
    // body's MediaQuery when it resizes the body, yet the keyboard is open.
    final keyboardOpen =
        MediaQueryData.fromView(View.of(context)).viewInsets.bottom > 0;
    final top = media.padding.top + ZodiannSpace.s4;
    final bottom =
        media.viewInsets.bottom + media.padding.bottom + ZodiannSpace.s4;
    final controller = widget.controller;
    final n = entries.length;
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          ZodiannSpace.s4,
          keyboardOpen ? top : 0,
          ZodiannSpace.s4,
          keyboardOpen ? 0 : bottom,
        ),
        child: Align(
          alignment: keyboardOpen
              ? Alignment.topCenter
              : Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: ZodiannSize.toastMaxWidth,
              maxHeight:
                  (box.maxHeight -
                      (keyboardOpen ? top + media.viewInsets.bottom : 0)) *
                  ZodiannSize.toastMaxHeightFraction,
            ),
            // `reverse` puts item 0 at the bottom edge, so the list is read
            // newest first: the newest is nearest the bottom and the oldest at
            // the top. Shrink-wrapped, so it is as tall as its toasts and the
            // empty space around them takes no taps.
            child: ListView.separated(
              controller: _scroll,
              reverse: true,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: n,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: ZodiannSpace.s2),
              findItemIndexCallback: (key) {
                if (key is! ValueKey<int>) return null;
                final i = entries.indexWhere((e) => e.id == key.value);
                return i < 0 ? null : n - 1 - i;
              },
              itemBuilder: (context, index) {
                final e = entries[n - 1 - index];
                final spec = e.spec;
                final dismissible = spec.kind != ZodiannToastKind.progress;
                final toast = ZodiannToast(
                  kind: spec.kind,
                  message: spec.message,
                  progress: spec.progress,
                  actionLabel: spec.actionLabel,
                  onAction: spec.onAction == null
                      ? null
                      : () => controller.fireAction(
                          e.id,
                          kind: spec.kind,
                          actionLabel: spec.actionLabel,
                        ),
                  actionSpent: e.actionSpent,
                  dismissLabel: dismissible ? spec.dismissLabel : null,
                  onDismiss: dismissible
                      ? () => controller.dismissByUser(e.id)
                      : null,
                );
                // One tree for every kind, so a progress toast that becomes a
                // result keeps its element. A swipe dismisses a result only, toward
                // the physical left in left-to-right and the physical right in
                // right-to-left (`endToStart` follows the text direction). There
                // is no resize animation: the rest of the stack closes up at
                // once (MASTER section 12).
                return Dismissible(
                  key: ValueKey<int>(e.id),
                  direction: dismissible
                      ? DismissDirection.endToStart
                      : DismissDirection.none,
                  resizeDuration: null,
                  onDismissed: (_) => controller.dismissByUser(e.id),
                  child: toast,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
