import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What confirming "Delete all data" does (ZOD-SET-005).
///
/// The Your data panel owns the button, the confirmation dialog and the
/// re-entry guard, and calls this only after an explicit confirm. The default
/// does nothing: ZOD-DAT-010 replaces it with the wipe (settings, saved squares,
/// first-launch reset).
final deleteAllDataProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);
