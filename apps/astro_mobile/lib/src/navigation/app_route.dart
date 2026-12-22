/// The app's screens, in the spec's Navigation table order (NAV-5).
///
/// The spec's route identifier is `#` plus the value's `name` (`#wheel`,
/// `#square`, …). It is an identifier only, not a web address: no URL
/// strategy is configured. [path] is the same identifier as a `go_router`
/// location, which must start with `/`. [wheel] is the default.
///
/// **App-level placeholder, not a public contract.** Feature packages must
/// never import the app layer. ZOD-NAV-001's top bar is route-independent
/// (the app shell maps routes to its copy), and so is ZOD-NAV-002's drawer
/// (it takes item data, not routes). ZOD-DAT-005 settled the question of a
/// feature-accessible route contract: none is needed while only the app layer
/// navigates (Open on Saved squares sets the feature's state, then the app
/// routes); the first navigation started from inside a feature package
/// reopens it.
enum AppRoute {
  wheel,
  square,
  saved,
  settings,
  about;

  /// The `go_router` location: `/` plus [name].
  String get path => '/$name';

  /// The screen a router location resolves to: exact equality with [path],
  /// else the wheel. The shell and `activeRouteProvider` both resolve the
  /// matched route through this, so the top bar and the drawer agree.
  static AppRoute fromPath(String path) =>
      values.firstWhere((route) => route.path == path, orElse: () => wheel);

  /// The screen a link names, or null when it names none (ZOD-NAV-003).
  ///
  /// Accepts no scheme or the `zodiann` scheme (a scheme URI must have an
  /// authority, so `zodiann:square` and `zodiann:/square` name nothing). A
  /// host form (`zodiann://square`) needs a path of `''`, `/` or `//` (go_router
  /// strips one trailing slash first); the path forms (`/square`,
  /// `zodiann:///square`) tolerate one trailing slash, not two.
  /// Queries and fragments are ignored. Names are case-sensitive, except that
  /// `Uri` lowercases a scheme and a host, so `zodiann://Square` and
  /// `ZODIANN://square` resolve.
  ///
  /// Invariant: `fromUri(raw) ?? wheel` must equal the screen the router
  /// settles on after go_router normalises the link and the redirect runs,
  /// otherwise the active-route seed would differ from the first
  /// configuration.
  static AppRoute? fromUri(Uri uri) {
    // go_router's own normalisation (`RouteConfiguration.normalizeUri`)
    // runs before the redirect sees a link: prepend a leading `/`, strip
    // exactly one trailing `/`. Applying it here, once, keeps this the same
    // answer for the raw link (the seed) and the normalised one (the
    // redirect). It also means a doubled trailing slash after a host
    // (`zodiann://square//`) is the same link as `zodiann://square/`.
    var path = uri.path;
    if (!path.startsWith('/')) path = '/$path';
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return fromRoutedUri(uri.replace(path: path));
  }

  /// [fromUri] for a URI go_router has already normalised, which is what the
  /// router's redirect receives: normalising it again would strip a second
  /// trailing slash (`zodiann:///square//` would open the square).
  static AppRoute? fromRoutedUri(Uri uri) {
    final path = uri.path;
    if (uri.hasScheme) {
      if (uri.scheme != 'zodiann' || !uri.hasAuthority) return null;
      if (uri.host.isNotEmpty) return path == '/' ? _named(uri.host) : null;
    }
    return path.startsWith('/') ? _named(path.substring(1)) : null;
  }

  static AppRoute? _named(String? name) {
    for (final route in values) {
      if (route.name == name) return route;
    }
    return null;
  }
}
