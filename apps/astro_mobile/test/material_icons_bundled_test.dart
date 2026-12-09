import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// The date picker draws its edit, month-arrow and year-dropdown buttons with
/// the Material icon font. Without `uses-material-design: true` in this app's
/// pubspec the font is not in the bundle, and the engine draws those code
/// points from a system fallback font: Chinese characters beside the Hebrew
/// text, found on the phone in the wheel's date picker.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the app bundle carries the Material icon font', () async {
    final manifest = jsonDecode(
      await rootBundle.loadString('FontManifest.json'),
    ) as List<dynamic>;
    final families = [
      for (final entry in manifest) (entry as Map<String, dynamic>)['family'],
    ];
    expect(families, contains('MaterialIcons'));
  });
}
