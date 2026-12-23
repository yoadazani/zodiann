// ZOD-NAV-001: the top bar's copy (screen titles and subtitles, the
// hamburger's label, the Square actions) and the wheel readout's headings
// (ZOD-WHL-009) and the Time panel's play button (ZOD-WHL-017) are the design
// kit's, verbatim, in
// English and Hebrew (product-owner decision: copy from kit.js only).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// kit.js key → the generated getter, per language.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'wheel': (l) => l.screenWheelTitle,
  'wheelSub': (l) => l.screenWheelSubtitle,
  'square': (l) => l.screenSquareTitle,
  'squareSub': (l) => l.screenSquareSubtitle,
  'saved': (l) => l.screenSavedTitle,
  'savedSub': (l) => l.screenSavedSubtitle,
  'settings': (l) => l.screenSettingsTitle,
  'settingsSub': (l) => l.screenSettingsSubtitle,
  'about': (l) => l.screenAboutTitle,
  'aboutSub': (l) => l.screenAboutSubtitle,
  'openMenu': (l) => l.openMenu,
  'save': (l) => l.actionSave,
  'exportXlsx': (l) => l.actionExportXlsx,
  'underPointer': (l) => l.underPointer,
  'within3': (l) => l.withinPointerOrb,
  'rotate': (l) => l.wheelDragRotate,
  'changeDate': (l) => l.wheelDragChangeDate,
  'rotateHint': (l) => l.wheelDragRotateHint,
  'dateTime': (l) => l.wheelTimeDateTime,
  'now': (l) => l.wheelTimeNow,
  'step': (l) => l.wheelTimeStep,
  'hour': (l) => l.wheelTimeStepHour,
  'day': (l) => l.wheelTimeStepDay,
  'week': (l) => l.wheelTimeStepWeek,
  'd30': (l) => l.wheelTimeStepThirtyDays,
  'play': (l) => l.wheelTimePlay,
  // The positions table (ZOD-WHL-018); ZOD-WHL-021 reuses the column names.
  'body': (l) => l.tableColumnBody,
  'sign': (l) => l.tableColumnSign,
  'position': (l) => l.tableColumnPosition,
  'motion': (l) => l.tableColumnMotion,
  'direct': (l) => l.motionDirect,
  'retro': (l) => l.motionRetrograde,
  'mean': (l) => l.motionMean,
  // The degree-crossings results (ZOD-WHL-021).
  'localDateTime': (l) => l.crossingsColumnDateTime,
  'crossings': (l) => l.crossingsTitle,
  'crossingsCount': (l) => l.crossingsCount(43),
  // The About hero (ZOD-ABT-001): the purpose sentence, verbatim from the kit.
  'aboutLead': (l) => l.aboutPurpose,
};

void main() {
  test('kit.js agrees', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();
    String block(String lang) {
      final start = RegExp('^  $lang: \\{', multiLine: true).firstMatch(kit)!;
      final end = RegExp(
        r'^\};',
        multiLine: true,
      ).allMatches(kit).firstWhere((m) => m.start > start.end);
      final body = kit.substring(start.end, end.start);
      if (lang == 'en') {
        final he = RegExp(r'^  he: \{', multiLine: true).firstMatch(body);
        return he == null ? body : body.substring(0, he.start);
      }
      return body;
    }

    String scalar(String block, String key) =>
        RegExp("(?<![A-Za-z])$key: '([^']*)'").firstMatch(block)!.group(1)!;

    for (final (lang, locale) in [
      ('en', const Locale('en')),
      ('he', const Locale('he')),
    ]) {
      final kitBlock = block(lang);
      final l = lookupZodiannLocalizations(locale);
      _keys.forEach((key, getter) {
        expect(getter(l), scalar(kitBlock, key), reason: '$lang $key');
      });
    }
  });

  // Not in the kit (ZOD-WHL-017): the play button's name while playing.
  test('the pause label reads as written', () {
    expect(
      lookupZodiannLocalizations(const Locale('en')).wheelTimePause,
      'Pause',
    );
    expect(
      lookupZodiannLocalizations(const Locale('he')).wheelTimePause,
      'השהיה',
    );
  });

  // Not in the kit (ZOD-WHL-018): a body with no position in the table.
  test('a body with no position reads as written', () {
    expect(
      lookupZodiannLocalizations(const Locale('en')).wheelPositionNone,
      'No position',
    );
    expect(
      lookupZodiannLocalizations(const Locale('he')).wheelPositionNone,
      'אין מיקום',
    );
  });

  // The change-date hint is inline in wheel.html, not in kit.js (ZOD-WHL-010).
  test('wheel.html agrees on the change-date hint', () {
    final html = File('../../design-reference/zodiann/_source/wheel.html')
        .readAsStringSync();
    // The first conditional after the drag-hint span is the hint's.
    final m = RegExp("LANG === 'he' \\? '([^']*)' : '([^']*)'")
        .firstMatch(html.substring(html.indexOf('class="drag-hint end"')))!;
    expect(
      lookupZodiannLocalizations(const Locale('he')).wheelDragChangeDateHint,
      m.group(1),
    );
    expect(
      lookupZodiannLocalizations(const Locale('en')).wheelDragChangeDateHint,
      m.group(2),
    );
  });
  // kit.js `localTz` is one fixed example string; the app builds it from the
  // device's zone (ZOD-WHL-014), so the templates must reproduce the example.
  test('the zone label templates reproduce the kit example', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();
    final en = RegExp("localTz: '([^']*)'").firstMatch(kit)!.group(1)!;
    final he = RegExp("localTz: '([^']*)'")
        .allMatches(kit)
        .elementAt(1)
        .group(1)!;
    expect(
      lookupZodiannLocalizations(const Locale('en'))
          .wheelTimeZoneDevice('Asia/Jerusalem', 'UTC+2'),
      en,
    );
    expect(
      lookupZodiannLocalizations(const Locale('he'))
          .wheelTimeZoneDevice('Asia/Jerusalem', 'UTC+2'),
      he,
    );
  });

  // ZOD-ABT-001: the About hero's version line. The kit has "Version 1.0.0" as
  // one string and "Build" as a label before a date; the app takes the version
  // and the date as values, so the templates must reproduce the kit's words
  // with them. The date arrives already formatted YYYY.MM.DD.
  test('the About version line reproduces the kit words', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();
    final versions = RegExp("version: '([^']*)'").allMatches(kit).toList();
    final builds = RegExp("build: '([^']*)'").allMatches(kit).toList();
    final en = lookupZodiannLocalizations(const Locale('en'));
    final he = lookupZodiannLocalizations(const Locale('he'));
    expect(en.aboutVersion('1.0.0'), versions[0].group(1));
    expect(he.aboutVersion('1.0.0'), versions[1].group(1));
    expect(en.aboutBuildDate('2026.11.09'), '${builds[0].group(1)} 2026.11.09');
    expect(he.aboutBuildDate('2026.11.09'), '${builds[1].group(1)} 2026.11.09');
  });
}
