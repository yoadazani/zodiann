import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

/// The device's IANA zone name (for example `Asia/Jerusalem`), or null when the
/// platform cannot say. It never throws: the Time panel's label then shows the
/// offset alone (ZOD-WHL-014, D2).
Future<String?> resolveDeviceZoneName() async {
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    final name = info.identifier.trim();
    return name.isEmpty ? null : name;
  } catch (error) {
    // A missing plugin is an Error, a platform failure an Exception.
    debugPrint('zodiann zone: device zone name unavailable: $error');
    return null;
  }
}
