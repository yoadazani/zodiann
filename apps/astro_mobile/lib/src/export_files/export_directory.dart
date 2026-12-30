import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// How long an export stays after it was made or last shared before a later
/// cleanup may delete it: the receiving app starts to read the file when the
/// share ends, so a file is never deleted within this time of that moment
/// (ZOD-XLS-011 D10).
const Duration exportCleanupGrace = Duration(hours: 1);

/// The start of the name of every exported Square file (`exportFileName`).
const String exportFilePrefix = 'gann-square-of-nine_';

/// The start of the name of every exported degree-crossings file
/// (`crossingExportFileName`, ZOD-XLS-013).
const String crossingExportFilePrefix = 'gann-degree-crossings_';

/// The start of the name of every exported wheel image
/// (`wheelImageFileName`, ZOD-XLS-015). The Square's images use
/// [exportFilePrefix].
const String wheelExportFilePrefix = 'gann-zodiac-wheel_';

/// Whether [name] is the name of an exported file: one of the three prefixes
/// and `.xlsx`, `.png` or `.pdf`, or `.csv`: no export writes one any more, but
/// an earlier build did, and its leftover file is still cleaned up. A backup's
/// copy and any other file are not.
bool isExportFileName(String name) =>
    (name.startsWith(exportFilePrefix) ||
        name.startsWith(crossingExportFilePrefix) ||
        name.startsWith(wheelExportFilePrefix)) &&
    (name.endsWith('.xlsx') ||
        name.endsWith('.csv') ||
        name.endsWith('.png') ||
        name.endsWith('.pdf'));

/// Where the export files are written: the `zodiann-export` folder of the app's
/// temporary directory, never under `share_plus` (that plugin clears its own
/// folder before every share and refuses a file inside it). Each export has a
/// folder of its own in it, named by the microseconds of its creation. Tests
/// override it.
final Provider<Future<Directory> Function()>
exportDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) =>
      () async => Directory(
        '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}zodiann-export',
      ),
);

/// Which export folders a share sheet is using, and when each share ended
/// (ZOD-XLS-011 D10).
///
/// A cleanup never takes a folder in use, nor one whose share ended within
/// [exportCleanupGrace]. The tracker is released when the sheet closes, so the
/// protection of a receiving app that goes on reading comes only from that
/// grace period. `share_plus` itself clears its cache folder when the next
/// share starts and overwrites a copy of the same name; the app cannot prevent
/// that.
final class ExportShareTracker {
  /// A tracker that takes the time from [now] (UTC; tests override it).
  ExportShareTracker({DateTime Function()? now})
    : _now = now ?? (() => DateTime.now().toUtc());

  final DateTime Function() _now;
  final Map<String, int> _active = {};
  final Map<String, DateTime> _ended = {};
  DateTime? _lastEnded;
  int _count = 0;

  /// Whether no share is in flight.
  bool get isIdle => _count == 0;

  /// Whether a share in flight uses the folder at [path].
  bool isActive(String path) => (_active[path] ?? 0) > 0;

  /// When the last share that used the folder at [path] ended, or `null`.
  DateTime? lastEnded(String path) => _ended[path];

  /// When the last share of any export ended, or `null`.
  DateTime? get lastEndedAny => _lastEnded;

  /// Registers a share of the folder at [path]. The returned function ends it;
  /// calling it again does nothing.
  void Function() begin(String path) {
    _active[path] = (_active[path] ?? 0) + 1;
    _count++;
    var ended = false;
    return () {
      if (ended) return;
      ended = true;
      final remaining = (_active[path] ?? 1) - 1;
      if (remaining <= 0) {
        _active.remove(path);
      } else {
        _active[path] = remaining;
      }
      _count--;
      final at = _now();
      _ended[path] = at;
      _lastEnded = at;
    };
  }
}

/// The app's [ExportShareTracker].
final Provider<ExportShareTracker> exportShareTrackerProvider =
    Provider<ExportShareTracker>((ref) => ExportShareTracker());

/// Deletes the export files older than [olderThan] before the next export,
/// best effort: never throws. (The wipe of "Delete all data" is
/// [wipeExportFiles].)
///
/// Age is counted from the later of an export's creation and the end of the
/// last share that used it ([tracker]); a folder a share is using stays, and
/// the `share_plus` copies of exports (Android only: there the temporary
/// directory is the cache directory, which holds that folder) stay while any
/// share is in flight. Only files named like an export go from `share_plus`, so
/// a backup's copy is never touched.
Future<void> deleteExportLeftovers(
  Directory directory, {
  required Duration olderThan,
  ExportShareTracker? tracker,
  DateTime Function()? now,
}) async {
  final at = (now ?? (() => DateTime.now().toUtc()))();
  bool isOld(DateTime since, DateTime? shareEnded) {
    final from = shareEnded != null && shareEnded.isAfter(since)
        ? shareEnded
        : since;
    return at.difference(from) >= olderThan;
  }

  try {
    if (await directory.exists()) {
      await for (final entry in directory.list()) {
        try {
          final path = entry.path;
          if (tracker?.isActive(path) ?? false) continue;
          final created = _createdAt(entry);
          if (isOld(created, tracker?.lastEnded(path))) {
            await entry.delete(recursive: true);
          }
        } on Object {
          // One leftover is not worth failing for.
        }
      }
    }
  } on Object {
    // A leftover file is not worth failing for.
  }
  try {
    if (!(tracker?.isIdle ?? true)) return;
    final shareCache = Directory(
      '${directory.parent.path}${Platform.pathSeparator}share_plus',
    );
    if (!await shareCache.exists()) return;
    await for (final entry in shareCache.list()) {
      final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entry is! File || !isExportFileName(name)) {
        continue;
      }
      try {
        if (isOld(
          (await entry.lastModified()).toUtc(),
          tracker?.lastEndedAny,
        )) {
          await entry.delete();
        }
      } on Object {
        // Already gone.
      }
    }
  } on Object {
    // A leftover file is not worth failing for.
  }
}

/// When the export at [entry] was made: its folder name is the microseconds of
/// its creation; any other entry falls back to its modification time.
DateTime _createdAt(FileSystemEntity entry) {
  final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
  final micros = int.tryParse(name);
  if (micros != null) {
    final made = DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
    // A clock that jumped back and forth leaves a name in the future: count
    // it from now, or the folder would stay for as long as the jump.
    final now = DateTime.now().toUtc();
    return made.isAfter(now) ? now : made;
  }
  return entry.statSync().modified.toUtc();
}

/// The wipe of "Delete all data" (ZOD-XLS-011 D10d): deletes the export files
/// and the `share_plus` copies at once, applying the protection of each export
/// on its own:
///
/// - an export whose share is in flight stays;
/// - an export whose share ended less than [grace] ago stays until that period
///   has passed (a later cleanup deletes it);
/// - every other export goes now: one never shared, one whose share ended
///   [grace] ago or more, and anything else in the export folder.
///
/// A `share_plus` copy stays only when its name is that of a protected export;
/// the other export copies go (an unprotected export of the same file name
/// shares the copy and keeps it). A backup's copy is never touched. Nothing
/// schedules the deletion of a protected export once its grace period ends: it
/// goes with the next export's cleanup or the next wipe.
///
/// The app cannot know when a receiving app has finished reading a shared file,
/// so [grace] is a conservative window, not a guarantee. Best effort: never
/// throws.
Future<void> wipeExportFiles(
  Future<Directory> Function() directory,
  ExportShareTracker tracker, {
  Duration grace = exportCleanupGrace,
  DateTime Function()? now,
}) async {
  try {
    final folder = await directory();
    final at = (now ?? (() => DateTime.now().toUtc()))();
    bool isProtected(String path) {
      if (tracker.isActive(path)) return true;
      final ended = tracker.lastEnded(path);
      return ended != null && at.difference(ended) < grace;
    }

    try {
      if (await folder.exists()) {
        await for (final entry in folder.list()) {
          try {
            if (!isProtected(entry.path)) {
              await entry.delete(recursive: true);
            }
          } on Object {
            // One leftover is not worth failing for.
          }
        }
        // Not recursive: it fails, harmlessly, when a share or an export
        // began meanwhile and left something in it.
        await folder.delete();
      }
    } on Object {
      // A leftover file is not worth failing for.
    }
    // What is still in the folder is what is protected (or began during the
    // wipe): the copies of those files stay.
    final keptNames = <String>{};
    try {
      if (await folder.exists()) {
        await for (final entry in folder.list(recursive: true)) {
          if (entry is File) keptNames.add(_lastSegment(entry));
        }
      }
    } on Object {
      // Nothing to keep.
    }
    await _deleteShareCopies(folder, keptNames);
  } on Object {
    // No temporary directory to look in: nothing to delete.
  }
}

/// Deletes the export copies `share_plus` made beside [folder], except those
/// named in [keep]. Only files named like an export; a backup's copy stays.
Future<void> _deleteShareCopies(Directory folder, Set<String> keep) async {
  try {
    final shareCache = Directory(
      '${folder.parent.path}${Platform.pathSeparator}share_plus',
    );
    if (!await shareCache.exists()) return;
    await for (final entry in shareCache.list()) {
      final name = _lastSegment(entry);
      if (entry is! File || !isExportFileName(name) || keep.contains(name)) {
        continue;
      }
      try {
        await entry.delete();
      } on Object {
        // Already gone.
      }
    }
  } on Object {
    // A leftover file is not worth failing for.
  }
}

String _lastSegment(FileSystemEntity entry) =>
    entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
