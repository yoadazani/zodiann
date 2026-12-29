// The ZOD-WHL-001 scanner behind wheel_single_provider_test.dart (ARCH-3).
//
// It counts SCREEN-STATE providers. A dependency-injection provider (for
// example the EphemerisPort binding, FND-005 Notes) needs an explicit
// decision and a named allowlist entry here.

import 'dart_source.dart';

/// A provider constructor call: an identifier ending in `Provider` at a word
/// start (`Provider(`, `NotifierProvider<A, B>(`, `NotifierProvider.autoDispose(`),
/// optionally with type arguments. Lowercase provider variables,
/// `ProviderScope`, `ProviderContainer` and `ProviderObserver` never match.
final _providerCtor = RegExp(
  r'\b(?:[A-Z]\w*)?Provider\b(?:\s*\.\s*\w+)*\s*(?:<[^;{}()]*>)?\s*\(',
);

final _codegen = RegExp(r'@[Rr]iverpod\b');

/// How many provider declarations [source] holds (code generation counts).
int countProviderDeclarations(String source) {
  final code = cleanDartSource(source);
  return _providerCtor.allMatches(code).length +
      _codegen.allMatches(code).length;
}

/// How many `ProviderScope(` / `ProviderContainer(` constructions [source] has.
int countScopes(String source) =>
    RegExp(r'\b(?:Uncontrolled)?Provider(?:Scope|Container)\s*\(')
        .allMatches(cleanDartSource(source))
        .length;

/// Whether [source] mentions riverpod (an import or a `ref.` use).
bool mentionsRiverpod(String source) {
  // Imports are read from the raw text: cleanDartSource blanks string
  // contents, import URIs included.
  final imports = RegExp(r'''import\s+['"][^'"]*riverpod''').hasMatch(source);
  return imports || RegExp(r'\bref\.').hasMatch(cleanDartSource(source));
}

/// The dependency-injection providers `feature_wheel` may declare besides the
/// one screen-state provider (ZOD-WHL-014, owner decision 2026-12-06), each
/// with its reason. They hold no screen state: the app or a test binds them.
const Map<String, String> injectionProviders = {
  'wheelEphemerisProvider':
      'the position source, bound by the app to the range-guarded port (D1)',
  'wheelClockProvider': 'the current instant, so tests fix the time (D3)',
  'deviceZoneNameProvider':
      'the device IANA zone name, resolved once by the app (D2)',
  'wheelTimeZoneProvider':
      'the device zone rule, so tests inject a fake zone (D7)',
  'wheelCrossingSearchProvider':
      'runs the crossing query off the UI thread, bound by the app '
      '(ZOD-WHL-021)',
  'wheelCrossingExportProvider':
      'runs the crossing export, bound by the app (ZOD-XLS-013)',
  'wheelToastControllerProvider':
      'where the progress toast of a crossing search is shown, bound by the app '
      'to its toast controller (ZOD-NFR-001, D7)',
  'wheelRestoreProvider':
      'the saved moment, drag mode and step the app restores on relaunch, '
      'read once per build; a read-only input, not screen state '
      '(ZOD-DAT-007, D7)',
  'wheelDeltaTForecastProvider':
      'the delta T forecast check for the moment, bound by the app from '
      'EphemerisStatus (ZOD-NFR-017, D8)',
};

/// The variable names the provider declarations in [source] are assigned to
/// (`final x = …Provider(`); a code-generated provider has no name here.
List<String> providerDeclarationNames(String source) {
  final code = cleanDartSource(source);
  final named = RegExp(
    r'\b(\w+)\s*=\s*(?:[A-Z]\w*)?Provider\b(?:\s*\.\s*\w+)*\s*(?:<[^;{}()]*>)?\s*\(',
  );
  return [for (final m in named.allMatches(code)) m[1]!];
}

/// How many provider declarations in [source] are screen state: all of them
/// except the named [injectionProviders].
int countScreenStateProviders(String source) {
  final allowed = providerDeclarationNames(source)
      .where(injectionProviders.containsKey)
      .length;
  return countProviderDeclarations(source) - allowed;
}
