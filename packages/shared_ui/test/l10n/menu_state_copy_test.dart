// ZOD-NAV-004: the spoken state of the top bar's hamburger (NAV-6).
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  test('menu state', () {
    for (final (language, collapsed, expanded) in [
      ('en', 'collapsed', 'expanded'),
      ('he', 'מכווץ', 'מורחב'),
    ]) {
      final l = lookupZodiannLocalizations(Locale(language));
      expect(l.menuCollapsed, collapsed, reason: language);
      expect(l.menuExpanded, expanded, reason: language);
    }
  });
}
