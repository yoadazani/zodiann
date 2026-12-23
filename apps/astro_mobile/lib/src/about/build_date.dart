/// The date the app was built, for the About hero (ZOD-ABT-001, plan D6).
///
/// It is a compile-time value, fixed into the binary when the app is built, so
/// a user who installs the app later still sees the build date. It is set by
/// `tool/build_release.dart` as `--dart-define=ZODIANN_BUILD_DATE=YYYY-MM-DD`
/// (the UTC date of the build). Debug and profile builds, `flutter run` and
/// `flutter test` carry none: this is null and the hero shows the version
/// alone. It is never derived from the build number and never from the
/// device's date.
library;

/// `YYYY-MM-DD` (a real calendar date) as `YYYY.MM.DD`, or null when [iso] is
/// empty or not such a date.
String? parseBuildDate(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
  if (m == null) return null;
  final year = int.parse(m.group(1)!);
  final month = int.parse(m.group(2)!);
  final day = int.parse(m.group(3)!);
  // DateTime rolls an impossible date over (February 30 becomes March 2), so
  // a date is real only if it comes back unchanged.
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return '${m.group(1)}.${m.group(2)}.${m.group(3)}';
}

/// The build date as shown (`YYYY.MM.DD`), or null when the build has none.
final String? appBuildDate = parseBuildDate(
  const String.fromEnvironment('ZODIANN_BUILD_DATE'),
);
