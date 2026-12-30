import 'dart:convert';

import 'package:gann_core/gann_core.dart';
import 'package:shared_storage/shared_storage.dart' show maxSavedSquares;

import '../localization/language.dart' show languageKey;
import '../settings/date_order_store.dart' show dateOrderKey;
import '../settings/square_defaults_store.dart'
    show squareDefaultModeKey, squareDefaultSizeKey, squareDefaultStepHoursKey;
import '../theme/theme_mode_provider.dart' show themeKey;

/// Why a backup file was refused (ZOD-DAT-008; DATA-3).
enum BackupProblem {
  /// Not JSON text (or not UTF-8).
  notJson,

  /// JSON, but not a Zodiann backup.
  notABackup,

  /// The `version` field is missing or is not a whole number.
  noVersion,

  /// Made by a newer version of the app.
  newerVersion,

  /// A field is malformed (a setting, a square, the version number).
  invalid,

  /// Larger than [BackupFile.maxBytes].
  tooLarge,

  /// More than 100 squares, which could never be stored.
  tooManySquares,
}

/// A backup file was refused; [problem] says why, [detail] is for logs only.
final class BackupFormatException implements Exception {
  /// Creates the refusal.
  const BackupFormatException(this.problem, [this.detail = '']);

  final BackupProblem problem;
  final String detail;

  @override
  String toString() => 'BackupFormatException(${problem.name}): $detail';
}

/// The single versioned JSON backup of all settings and saved squares
/// (ZOD-DAT-008; DATA-3):
/// `{"format":"zodiann-backup","version":1,"exportedAt":…,"settings":{…},
/// "squares":[…]}`.
///
/// [settings] is a snapshot of the settings store (key name to a `bool`,
/// `int`, `double`, `String` or `List<String>`), so a setting added later is
/// carried without a format change.
final class BackupFile {
  /// Creates a backup.
  const BackupFile({
    required this.exportedAt,
    required this.settings,
    required this.squares,
  });

  /// The newest version this app writes and reads.
  static const int currentVersion = 1;

  /// The largest file accepted, in bytes (a backup is far smaller).
  static const int maxBytes = 5 * 1024 * 1024;

  static const String _format = 'zodiann-backup';

  /// When the file was made (UTC); `null` when the file does not say.
  final DateTime? exportedAt;

  final Map<String, Object> settings;
  final List<SquareConfig> squares;

  /// The file text. Throws [ArgumentError] for a non-finite double setting.
  String encode() {
    final keys = settings.keys.toList()..sort();
    for (final key in keys) {
      final value = settings[key];
      if (value is double && !value.isFinite) {
        throw ArgumentError.value(value, key, 'must be finite');
      }
    }
    return const JsonEncoder.withIndent('  ').convert({
      'format': _format,
      'version': currentVersion,
      if (exportedAt != null)
        'exportedAt': exportedAt!.toUtc().toIso8601String(),
      'settings': {for (final key in keys) key: settings[key]},
      'squares': [for (final square in squares) square.toJson()],
    });
  }

  /// Parses and validates [text]. Throws [BackupFormatException]; a file is
  /// accepted whole or refused whole.
  static BackupFile decode(String text) {
    if (text.startsWith('﻿')) text = text.substring(1);
    if (utf8.encode(text).length > maxBytes) {
      throw const BackupFormatException(BackupProblem.tooLarge);
    }
    final Object? root;
    try {
      root = jsonDecode(text);
    } on FormatException catch (e) {
      throw BackupFormatException(BackupProblem.notJson, e.message);
    }
    if (root is! Map<String, Object?> || root['format'] != _format) {
      throw const BackupFormatException(BackupProblem.notABackup);
    }
    final version = root['version'];
    if (version is! int) {
      throw const BackupFormatException(BackupProblem.noVersion);
    }
    if (version > currentVersion) {
      throw const BackupFormatException(BackupProblem.newerVersion);
    }
    if (version < 1) {
      throw BackupFormatException(BackupProblem.invalid, 'version $version');
    }

    final exportedRaw = root['exportedAt'];
    DateTime? exportedAt;
    if (exportedRaw != null) {
      exportedAt = exportedRaw is String
          ? DateTime.tryParse(exportedRaw)?.toUtc()
          : null;
      if (exportedAt == null) {
        throw const BackupFormatException(BackupProblem.invalid, 'exportedAt');
      }
    }

    final settingsRaw = root['settings'];
    final squaresRaw = root['squares'];
    if (settingsRaw is! Map<String, Object?> || squaresRaw is! List<Object?>) {
      throw const BackupFormatException(
        BackupProblem.invalid,
        'settings or squares has the wrong type',
      );
    }
    if (squaresRaw.length > maxSavedSquares) {
      throw const BackupFormatException(BackupProblem.tooManySquares);
    }

    final settings = <String, Object>{};
    for (final entry in settingsRaw.entries) {
      settings[entry.key] = _setting(entry.key, entry.value);
    }
    final squares = <SquareConfig>[];
    for (final json in squaresRaw) {
      try {
        squares.add(SquareConfig.fromJson(json));
      } on FormatException catch (e) {
        throw BackupFormatException(BackupProblem.invalid, e.message);
      }
    }
    return BackupFile(
      exportedAt: exportedAt,
      settings: Map.unmodifiable(settings),
      squares: List.unmodifiable(squares),
    );
  }

  static final Map<String, Type> _owned = {
    themeKey.name: String,
    languageKey.name: String,
    dateOrderKey.name: String,
    squareDefaultModeKey.name: String,
    squareDefaultSizeKey.name: int,
    squareDefaultStepHoursKey.name: int,
  };

  static Object _setting(String key, Object? value) {
    if (key.isEmpty) {
      throw const BackupFormatException(BackupProblem.invalid, 'empty key');
    }
    final Object checked = switch (value) {
      final bool v => v,
      final int v => v,
      final double v => v,
      final String v => v,
      final List<Object?> v when v.every((e) => e is String) =>
        List<String>.from(v),
      _ => throw BackupFormatException(
        BackupProblem.invalid,
        'setting "$key" has an unsupported value',
      ),
    };
    final owned = _owned[key];
    if (owned != null && checked.runtimeType != owned) {
      throw BackupFormatException(
        BackupProblem.invalid,
        'setting "$key" must be a $owned',
      );
    }
    return checked;
  }
}
