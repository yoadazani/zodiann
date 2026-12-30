// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'zodiann_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class ZodiannLocalizationsEn extends ZodiannLocalizations {
  ZodiannLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Zodiann';

  @override
  String get signAries => 'Aries';

  @override
  String get signTaurus => 'Taurus';

  @override
  String get signGemini => 'Gemini';

  @override
  String get signCancer => 'Cancer';

  @override
  String get signLeo => 'Leo';

  @override
  String get signVirgo => 'Virgo';

  @override
  String get signLibra => 'Libra';

  @override
  String get signScorpio => 'Scorpio';

  @override
  String get signSagittarius => 'Sagittarius';

  @override
  String get signCapricorn => 'Capricorn';

  @override
  String get signAquarius => 'Aquarius';

  @override
  String get signPisces => 'Pisces';

  @override
  String get bodySun => 'Sun';

  @override
  String get bodyMoon => 'Moon';

  @override
  String get bodyMercury => 'Mercury';

  @override
  String get bodyVenus => 'Venus';

  @override
  String get bodyMars => 'Mars';

  @override
  String get bodyJupiter => 'Jupiter';

  @override
  String get bodySaturn => 'Saturn';

  @override
  String get bodyUranus => 'Uranus';

  @override
  String get bodyNeptune => 'Neptune';

  @override
  String get bodyPluto => 'Pluto';

  @override
  String get bodyNode => 'Mean node';

  @override
  String get aspectConjunction => 'Conjunction';

  @override
  String get aspectSextile => 'Sextile';

  @override
  String get aspectSquare => 'Square';

  @override
  String get aspectTrine => 'Trine';

  @override
  String get aspectOpposition => 'Opposition';

  @override
  String get directionWest => 'west';

  @override
  String get directionNorthWest => 'north-west';

  @override
  String get directionNorth => 'north';

  @override
  String get directionNorthEast => 'north-east';

  @override
  String get directionEast => 'east';

  @override
  String get directionSouthEast => 'south-east';

  @override
  String get directionSouth => 'south';

  @override
  String get directionSouthWest => 'south-west';

  @override
  String get screenWheelTitle => 'Zodiac wheel';

  @override
  String get screenWheelSubtitle => 'Tropical geocentric positions';

  @override
  String get screenSquareTitle => 'Gann Square of Nine';

  @override
  String get screenSquareSubtitle => 'Spiral, angles and highlights';

  @override
  String get screenSavedTitle => 'Saved squares';

  @override
  String get screenSavedSubtitle => 'Stored on this device';

  @override
  String get screenSettingsTitle => 'Settings';

  @override
  String get screenSettingsSubtitle => 'Language, theme, orbs and defaults';

  @override
  String get settingsPanelLanguageRegion => 'Language and region';

  @override
  String get settingsPanelAppearance => 'Appearance';

  @override
  String get settingsPanelSquareDefaults => 'Square defaults';

  @override
  String get settingsPanelYourData => 'Your data';

  @override
  String get settingsPanelWheelComputation => 'Wheel and computation';

  @override
  String get settingsLanguageLabel => 'Language';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get settingsLanguageHebrew => 'עברית';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsDateOrderLabel => 'Date order in English';

  @override
  String get settingsDateOrderHint => 'Hebrew always uses day.month.year';

  @override
  String get settingsDateOrderDmy => 'Day/month/year';

  @override
  String get settingsDateOrderMdy => 'Month/day/year';

  @override
  String get settingsTimeFormatLabel => 'Time format';

  @override
  String get settingsTimeFormatValue => '24-hour, in both languages';

  @override
  String get settingsTimeZoneLabel => 'Time zone';

  @override
  String get settingsTimeZoneHint =>
      '4-hour steps are measured in absolute time';

  @override
  String settingsTimeZoneValue(String zone, String offset) {
    return 'Device, $zone ($offset)';
  }

  @override
  String settingsTimeZoneValueNoName(String offset) {
    return 'Device ($offset)';
  }

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsReducedMotionLabel => 'Reduced motion';

  @override
  String get settingsReducedMotionHint =>
      'Playback and automatic rotation jump without animation';

  @override
  String get settingsReducedMotionValue => 'Follows the system setting';

  @override
  String get settingsSquareModeLabel => 'Default mode';

  @override
  String get settingsSquareModeNumbers => 'Numbers';

  @override
  String get settingsSquareModeDates => 'Dates';

  @override
  String get settingsSquareModeDateTime => 'Date and time';

  @override
  String get settingsSquareSizeLabel => 'Default size';

  @override
  String get settingsSquareStepLabel => 'Step in date and time mode';

  @override
  String settingsSquareStepValue(int hours) {
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hoursString hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get settingsSquareStepDecrease => 'Decrease step by one hour';

  @override
  String get settingsSquareStepIncrease => 'Increase step by one hour';

  @override
  String get screenAboutTitle => 'About and sources';

  @override
  String get screenAboutSubtitle => 'Version, sources and method';

  @override
  String get openMenu => 'Open menu';

  @override
  String get menuCollapsed => 'collapsed';

  @override
  String get menuExpanded => 'expanded';

  @override
  String get actionSave => 'Save';

  @override
  String get actionExportXlsx => 'Export to Excel';

  @override
  String get actionExportMenuXlsx => 'Export to Excel';

  @override
  String get actionExportMenuHint => 'Export options';

  @override
  String get actionExport => 'Export';

  @override
  String get actionExportMenuImagePng => 'Export image (PNG)';

  @override
  String get actionExportMenuPdf => 'Export as PDF';

  @override
  String get exportThemeTitle => 'Export theme';

  @override
  String get exportThemeMessage =>
      'Choose how the image looks, whatever the app is showing.';

  @override
  String get exportThemeLight => 'Light';

  @override
  String get exportThemeDark => 'Dark';

  @override
  String get exportThemeConfirm => 'Export';

  @override
  String get exportThemeCancel => 'Cancel';

  @override
  String get closeMenu => 'Close menu';

  @override
  String get drawerGroupAnalysis => 'Analysis';

  @override
  String get drawerGroupLibrary => 'Library and app';

  @override
  String get drawerDescWheel =>
      'Planet positions, aspects and degree crossings';

  @override
  String get drawerDescSquare => 'Numbers, days or 4-hour blocks on the spiral';

  @override
  String get drawerDescSaved => 'Return to squares you named';

  @override
  String get drawerDescSettings => 'Language, theme, orbs, defaults';

  @override
  String get drawerDescAbout => 'Computation sources and method';

  @override
  String drawerVersion(String version) {
    return 'Version $version';
  }

  @override
  String get drawerOffline => 'All data stays on this device';

  @override
  String rangeOutsideSupported(String start, String end) {
    return 'This date is outside the supported range ($start to $end). Choose a date within it.';
  }

  @override
  String get rangeDataUnavailable =>
      'Position data for this date is not available on this device.';

  @override
  String get deltaTForecastBanner =>
      'Dates this far ahead use a forecast of ΔT, so the Moon\'s position is less accurate.';

  @override
  String get storageUnavailableBanner =>
      'Storage isn\'t available on this device, so changes can\'t be saved. The app keeps working, but your changes will be lost when you close it.';

  @override
  String get storageFullBanner =>
      'This device is out of storage space, so changes can\'t be saved. The app keeps working, but your changes will be lost when you close it.';

  @override
  String get underPointer => 'Under the pointer';

  @override
  String get withinPointerOrb => 'Within 3° of the pointer';

  @override
  String aspectLegendPair(String first, String second) {
    return '$first, $second';
  }

  @override
  String get wheelDragRotate => 'Rotate wheel';

  @override
  String get wheelDragChangeDate => 'Change date';

  @override
  String get wheelDragRotateHint => 'Drag to turn the wheel. Time stays fixed.';

  @override
  String get wheelDragChangeDateHint =>
      'Drag counterclockwise to move time forward, one degree per day.';

  @override
  String get wheelSemanticsLabel => 'Zodiac wheel, pointer position';

  @override
  String wheelSemanticsValue(String sign, int degree, int minute) {
    return '$sign, degree $degree, minute $minute';
  }

  @override
  String get wheelActionCcw1 => 'Turn 1 degree counterclockwise';

  @override
  String get wheelActionCcw10 => 'Turn 10 degrees counterclockwise';

  @override
  String get wheelActionCw1 => 'Turn 1 degree clockwise';

  @override
  String get wheelActionCw10 => 'Turn 10 degrees clockwise';

  @override
  String wheelPositionsUnavailable(String bodies) {
    return 'No position for $bodies';
  }

  @override
  String get wheelTimeDateTime => 'Date and time';

  @override
  String get wheelTimeNow => 'Now';

  @override
  String get wheelTimeTitle => 'Time';

  @override
  String get wheelPositionsTitle => 'Positions';

  @override
  String wheelPositionsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString bodies';
  }

  @override
  String get wheelTimeOpenPicker => 'Open the calendar';

  @override
  String wheelTimeZoneDevice(String zone, String offset) {
    return 'Device time, $zone ($offset)';
  }

  @override
  String wheelTimeZoneDeviceNoName(String offset) {
    return 'Device time ($offset)';
  }

  @override
  String wheelTimeErrorFormat(String example) {
    return 'Enter the date and time like $example, in 24-hour time.';
  }

  @override
  String get wheelTimeErrorSkipped =>
      'That time does not exist in your time zone, because the clock changes then. Choose another time.';

  @override
  String get tableColumnBody => 'Body';

  @override
  String get tableColumnSign => 'Sign';

  @override
  String get tableColumnPosition => 'Position';

  @override
  String get tableColumnMotion => 'Motion';

  @override
  String get motionDirect => 'Direct';

  @override
  String get motionRetrograde => 'Retrograde';

  @override
  String get motionMean => 'Mean';

  @override
  String get wheelPositionNone => 'No position';

  @override
  String get wheelTimeStep => 'Step';

  @override
  String get wheelTimeStepHour => 'Hour';

  @override
  String get wheelTimeStepDay => 'Day';

  @override
  String get wheelTimeStepWeek => 'Week';

  @override
  String get wheelTimeStepThirtyDays => '30 days';

  @override
  String get wheelTimeStepBack => 'Back';

  @override
  String get wheelTimeStepForward => 'Forward';

  @override
  String get wheelTimePlay => 'Play';

  @override
  String get wheelTimePause => 'Pause';

  @override
  String wheelSnapToBody(String body) {
    return 'Rotate wheel to $body';
  }

  @override
  String get crossingsFilterFrom => 'From';

  @override
  String get crossingsFilterTo => 'To';

  @override
  String get crossingsFilterDegree => 'Degree';

  @override
  String get crossingsFilterAllButMoon => 'All except the Moon';

  @override
  String get crossingsFilterAnySign => 'Any sign';

  @override
  String crossingsErrorDateFormat(String example) {
    return 'Enter a date like $example.';
  }

  @override
  String crossingsErrorEndBeforeStart(String from) {
    return 'To is before From. Choose $from or later.';
  }

  @override
  String crossingsErrorTooLong(int days, String latest) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);

    return 'The range can be at most $daysString days. Choose $latest or earlier.';
  }

  @override
  String get crossingsColumnDateTime => 'Local date and time';

  @override
  String crossingsRowMove(String body, String sign) {
    return '$body → $sign';
  }

  @override
  String get crossingsShowOnWheel => 'Show on wheel';

  @override
  String get crossingsTitle => 'Degree crossings';

  @override
  String crossingsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString crossings',
      one: '1 crossing',
    );
    return '$_temp0';
  }

  @override
  String get crossingsComputing => 'Computing crossings…';

  @override
  String crossingsComputingToast(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Computing crossings… $percentString%';
  }

  @override
  String get crossingsStop => 'Stop';

  @override
  String get crossingsCanceled =>
      'Computation canceled. Change the filters or dates to compute again.';

  @override
  String get toastDismiss => 'Dismiss';

  @override
  String exportPreparing(String name) {
    return 'Preparing $name';
  }

  @override
  String exportSaved(String name) {
    return 'Saved $name';
  }

  @override
  String get exportShare => 'Share';

  @override
  String get exportCanceled => 'Export canceled';

  @override
  String get exportErrorStorage =>
      'Export failed: not enough storage space. Free some space and try again.';

  @override
  String get exportErrorUnsupported =>
      'Export failed: this square can\'t be written to an Excel file. Change its anchor or size and try again.';

  @override
  String get exportErrorUnexpected =>
      'Export failed: something went wrong while building the file. Try again.';

  @override
  String get crossingsNone => 'No crossings match these filters.';

  @override
  String get crossingsFailed => 'The crossings could not be computed.';

  @override
  String get crossingsDatesNotSearchable =>
      'These dates cannot be searched. Choose other dates.';

  @override
  String get squareModeLabel => 'Mode';

  @override
  String get squareModeNumbers => 'Numbers';

  @override
  String get squareModeDates => 'Dates';

  @override
  String get squareModeDateTime => 'Date and time';

  @override
  String get squareAnchorLabel => 'Anchor';

  @override
  String get squareAnchorToday => 'Anchor to today';

  @override
  String get squareAnchorNow => 'Anchor to now';

  @override
  String get squareAnchorOpenPicker => 'Open the calendar';

  @override
  String squareAnchorErrorDate(String example) {
    return 'Enter the date like $example.';
  }

  @override
  String squareAnchorErrorDateTime(String example) {
    return 'Enter the date and time like $example, in 24-hour time.';
  }

  @override
  String get squareAnchorErrorSkipped =>
      'That time does not exist in your time zone, because the clock changes then. Choose another time.';

  @override
  String get squareSizeLabel => 'Size';

  @override
  String get squareSizeCustom => 'Custom';

  @override
  String get squareCellsLabel => 'Cells';

  @override
  String squareCellsSummary(int count, int side) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString cells, $side × $side';
  }

  @override
  String squareCellsError(int min, int max, int side) {
    final intl.NumberFormat minNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String minString = minNumberFormat.format(min);
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Enter a whole number of cells from $minString to $maxString (the largest square is $side × $side).';
  }

  @override
  String get squareShowToday => 'Show up to today';

  @override
  String get squareShowNow => 'Show up to now';

  @override
  String get squareShowTodayAnchorAfter =>
      'The anchor is after today, so there is no today cell to show. Move the anchor back to see today.';

  @override
  String get squareShowNowAnchorAfter =>
      'The anchor is after now, so there is no current cell to show. Move the anchor back to see now.';

  @override
  String squareShowTodayTooFar(int count, int side) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Today is more than $countString cells from the anchor. The square stopped at the largest size, $side × $side.';
  }

  @override
  String squareShowNowTooFar(int count, int side) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Now is more than $countString cells from the anchor. The square stopped at the largest size, $side × $side.';
  }

  @override
  String get tagToday => 'Today';

  @override
  String squareTodayCellNumber(int cell) {
    final intl.NumberFormat cellNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String cellString = cellNumberFormat.format(cell);

    return 'Cell $cellString';
  }

  @override
  String get tagAxis => 'Axis';

  @override
  String get tagDiag => 'Diagonal';

  @override
  String get tagEighth => 'Eighth';

  @override
  String get tagNone => 'No highlight';

  @override
  String get tagCenter => 'Center';

  @override
  String get squareDetailsCell => 'Cell';

  @override
  String get squareDetailsSquared => 'Squared';

  @override
  String get squareDetailsRoot => 'Square root';

  @override
  String get squareDetailsRing => 'Ring';

  @override
  String squareDetailsRingCells(int ring, int cells) {
    return '$ring ($cells cells)';
  }

  @override
  String get squareDetailsAngle => 'Angle';

  @override
  String get squareDetailsDirection => 'Direction';

  @override
  String get squareDetailsOffset => 'Offset from center';

  @override
  String get squareDetailsMultiple45 => 'Multiple of 45°';

  @override
  String get squareDetailsMultiple22Half => 'Multiple of 22.5°';

  @override
  String get squareDetailsYes => 'Yes';

  @override
  String get squareDetailsNo => 'No';

  @override
  String squareDirectionAxis(String direction) {
    return 'Axis, $direction';
  }

  @override
  String squareDirectionDiagonal(String direction) {
    return 'Diagonal, $direction';
  }

  @override
  String get squareDirectionBetween => 'Between the axes and the diagonals';

  @override
  String squareOffsetLeft(int count) {
    return '$count left';
  }

  @override
  String squareOffsetRight(int count) {
    return '$count right';
  }

  @override
  String squareOffsetUp(int count) {
    return '$count up';
  }

  @override
  String squareOffsetDown(int count) {
    return '$count down';
  }

  @override
  String squareOffsetBoth(String horizontal, String vertical) {
    return '$horizontal, $vertical';
  }

  @override
  String get squareOffsetAtCenter => 'At the center';

  @override
  String squareCompassTowards(String direction) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'west': 'west',
      'northWest': 'north-west',
      'north': 'north',
      'northEast': 'north-east',
      'east': 'east',
      'southEast': 'south-east',
      'south': 'south',
      'southWest': 'south-west',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String squareLineAxis(String angle, String direction) {
    return 'Blue: on the $angle° axis, $direction of the center';
  }

  @override
  String squareLineDiagonal(String angle, String direction) {
    return 'Yellow: on the $angle° diagonal, $direction of the center';
  }

  @override
  String squareLineEighth(String angle) {
    return 'Gray: $angle° is a multiple of 22.5°';
  }

  @override
  String squareLineNone(String angle) {
    return 'Not highlighted: $angle° is not a multiple of 22.5°';
  }

  @override
  String get squareLineCenter => 'The center has no angle';

  @override
  String get squareAxisWest => 'W';

  @override
  String get squareAxisNorth => 'N';

  @override
  String get squareAxisEast => 'E';

  @override
  String get squareAxisSouth => 'S';

  @override
  String get squareScrollHint => 'Swipe the square sideways';

  @override
  String get longDatePattern => 'EEEE, d MMMM y';

  @override
  String get longDatePatternMonthFirst => 'EEEE, MMMM d, y';

  @override
  String squareDetailsDateTime(String date, String time) {
    return '$date, $time';
  }

  @override
  String squareDaysAfter(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days after the anchor',
      one: '1 day after the anchor',
    );
    return '$_temp0';
  }

  @override
  String squareHoursAfter(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString hours after the anchor',
      one: '1 hour after the anchor',
    );
    return '$_temp0';
  }

  @override
  String get squareLegendAxis => 'Axes';

  @override
  String get squareLegendAxisAngles => '0°, 90°, 180°, 270°';

  @override
  String get squareLegendDiagonal => 'Diagonals';

  @override
  String get squareLegendDiagonalAngles => '45°, 135°, 225°, 315°';

  @override
  String get squareLegendEighth => 'Eighths';

  @override
  String get squareLegendEighthAngles => 'other multiples of 22.5°';

  @override
  String get squareLegendCenter => 'Center';

  @override
  String get squareLegendToday => 'Today';

  @override
  String get squareLegendSelected => 'Selected';

  @override
  String get squareLegendAngleRule =>
      'Angle = 45° × i ÷ k, where k is the ring and i counts steps clockwise from the axis of cell 2, west of the center.';

  @override
  String get squareCellNotSelected => 'not selected';

  @override
  String get settingsDataExportLabel => 'Export backup';

  @override
  String get settingsDataExportHint =>
      'One JSON file with your settings and saved squares';

  @override
  String get settingsDataExportButton => 'Export';

  @override
  String get settingsDataImportLabel => 'Import backup';

  @override
  String get settingsDataImportHint =>
      'Replaces settings and adds the squares from the file';

  @override
  String get settingsDataImportButton => 'Import';

  @override
  String get settingsDataDeleteLabel => 'Delete all data';

  @override
  String get settingsDataDeleteHint =>
      'Removes settings and all saved squares from this device';

  @override
  String get settingsDataDeleteButton => 'Delete';

  @override
  String get settingsDataDeleteDialogTitle => 'Delete all data?';

  @override
  String get settingsDataDeleteDialogMessage =>
      'Your settings and all saved squares will be removed from this device. This cannot be undone. Export a backup first if you may need them.';

  @override
  String get settingsDataDeleteCancel => 'Cancel';

  @override
  String get settingsDataDeleteConfirm => 'Delete all data';

  @override
  String savedCount(int count, int max) {
    return '$count of $max saved';
  }

  @override
  String get savedSave => 'Save current square';

  @override
  String get savedOpen => 'Open';

  @override
  String get savedUpdated => 'Updated';

  @override
  String savedRename(String name) {
    return 'Rename $name';
  }

  @override
  String savedDelete(String name) {
    return 'Delete $name';
  }

  @override
  String savedMore(String name) {
    return 'More actions for $name';
  }

  @override
  String get savedMenuRename => 'Rename';

  @override
  String get savedMenuDelete => 'Delete';

  @override
  String savedSizeMeta(int side) {
    return '$side×$side';
  }

  @override
  String savedSizeMetaCustom(int side) {
    return '$side×$side (Custom)';
  }

  @override
  String savedAnchorMeta(String anchor) {
    return 'Anchor $anchor';
  }

  @override
  String get savedEmptyTitle => 'No saved squares yet';

  @override
  String get savedEmptyBody =>
      'Build a square, then use Save to keep its mode, anchor and size here.';

  @override
  String get savedEmptyAction => 'Open the Square of Nine';

  @override
  String get savedLoadError => 'Saved squares could not be read.';

  @override
  String get savedLoadRetry => 'Try again';

  @override
  String get savedSaveDialogTitle => 'Save square';

  @override
  String get savedSaveDialogMessage =>
      'Saves the mode, anchor, size and highlights.';

  @override
  String get savedSaveNameLabel => 'Name';

  @override
  String get savedSaveCancel => 'Cancel';

  @override
  String get savedSaveConfirm => 'Save';

  @override
  String get savedSaveNameRequired => 'Enter a name.';

  @override
  String get savedSaveCapTitle => 'Saved squares are full';

  @override
  String savedSaveCapMessage(int max) {
    return 'You have saved the most squares allowed ($max). Delete one to save another.';
  }

  @override
  String get savedSaveCapOk => 'OK';

  @override
  String savedDeleteDialogTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get savedDeleteDialogMessage =>
      'This saved square will be removed from this device. This cannot be undone.';

  @override
  String get savedDeleteCancel => 'Cancel';

  @override
  String get savedDeleteConfirm => 'Delete';

  @override
  String get settingsDataImportConfirmTitle => 'Import this backup?';

  @override
  String settingsDataImportConfirmMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count squares will be added',
      one: '1 square will be added',
      zero: 'No squares will be added',
    );
    return '$_temp0, and your current settings will be replaced. Your saved squares are kept.';
  }

  @override
  String get settingsDataImportCancel => 'Cancel';

  @override
  String get settingsDataImportDoneTitle => 'Backup imported';

  @override
  String settingsDataImportDoneMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count squares were added',
      one: '1 square was added',
      zero: 'No squares were added',
    );
    return '$_temp0, and your settings were replaced.';
  }

  @override
  String get settingsDataImportRejectedTitle => 'This file can\'t be imported';

  @override
  String get settingsDataImportNotJson =>
      'This file can\'t be read as a backup. Nothing was imported.';

  @override
  String get settingsDataImportNotABackup =>
      'This file is not a Zodiann backup. Nothing was imported.';

  @override
  String get settingsDataImportNoVersion =>
      'This backup has no version number, so it can\'t be read safely. Nothing was imported.';

  @override
  String get settingsDataImportNewerVersion =>
      'This backup was made by a newer version of Zodiann. Update the app and try again. Nothing was imported.';

  @override
  String get settingsDataImportInvalid =>
      'This backup is damaged or incomplete. Nothing was imported.';

  @override
  String settingsDataImportTooLarge(int mb) {
    return 'This file is too large to be a backup (the limit is $mb MB). Nothing was imported.';
  }

  @override
  String settingsDataImportTooManySquares(int max) {
    return 'This backup holds more than the $max squares Zodiann can keep. Nothing was imported.';
  }

  @override
  String get settingsDataImportCapTitle => 'Not enough room';

  @override
  String settingsDataImportCapMessage(int inFile, int stored, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      inFile,
      locale: localeName,
      other: '$inFile squares',
      one: '1 square',
    );
    return 'The backup has $_temp0 and you already have $stored saved. That would pass the limit of $max. Nothing was imported. Delete some saved squares and try again.';
  }

  @override
  String get settingsDataImportFullMessage =>
      'Your saved squares filled up before the import finished. Nothing was imported. Delete some saved squares and try again.';

  @override
  String get settingsDataImportPartialTitle => 'Import incomplete';

  @override
  String get settingsDataImportPartialMessage =>
      'The squares were added, but your settings could not be replaced.';

  @override
  String get settingsDataImportFailedTitle => 'Import failed';

  @override
  String get settingsDataImportFailedMessage =>
      'Nothing was imported. Please try again.';

  @override
  String get settingsDataExportFailedTitle => 'Export failed';

  @override
  String get settingsDataExportFailedMessage =>
      'The backup could not be made. Please try again.';

  @override
  String get settingsDataExportSkippedTitle => 'Some squares are missing';

  @override
  String settingsDataExportSkippedMessage(int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other: '$skipped saved squares could not be read and are',
      one: '1 saved square could not be read and is',
    );
    return '$_temp0 not in the backup.';
  }

  @override
  String get settingsDataResultOk => 'OK';

  @override
  String get settingsDataDeleteBusyTitle => 'Another operation is running';

  @override
  String get settingsDataDeleteBusyMessage =>
      'Nothing was deleted, because an import is still running. Wait for it to finish and try again.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String aboutBuildDate(String date) {
    return 'Build $date';
  }

  @override
  String get aboutPurpose =>
      'A precise instrument for time cycles: real planet positions on a zodiac wheel, and the Gann Square of Nine where every cell is a number, a day or a 4-hour block.';

  @override
  String get aboutPrivacyTitle => 'Privacy';

  @override
  String get aboutPrivacyText =>
      'No account, no network access, no analytics. Settings and saved squares stay on this device.';

  @override
  String get aboutNotAdviceTitle => 'Not advice';

  @override
  String get aboutNotAdviceText =>
      'Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell.';

  @override
  String get aboutSourcesTitle => 'Computation sources';

  @override
  String get aboutSourcesColSource => 'Source';

  @override
  String get aboutSourcesColRole => 'Role';

  @override
  String get aboutSourcesColAccuracy => 'Accuracy';

  @override
  String get aboutSourceSwissName => 'Swiss Ephemeris, JPL data files';

  @override
  String get aboutSourceSwissRole => 'Primary source';

  @override
  String get aboutSourceSwissAccuracy => 'Sub-arcsecond';

  @override
  String get aboutSourceMoshierName => 'Swiss Ephemeris, Moshier';

  @override
  String get aboutSourceMoshierRole =>
      'When the files are missing, with a message';

  @override
  String get aboutSourceMoshierAccuracy => 'Lower than the files';

  @override
  String get aboutSourceEngineName => 'astronomy-engine';

  @override
  String get aboutSourceEngineRole => 'Backup and test comparison';

  @override
  String get aboutSourceEngineAccuracy => 'An arcminute or better';

  @override
  String get aboutSourceHorizonsName => 'JPL Horizons';

  @override
  String get aboutSourceHorizonsRole => 'Reference data for tests only';

  @override
  String get aboutSourceHorizonsAccuracy => 'The reference';

  @override
  String get aboutMethodTitle => 'Method settings';

  @override
  String get aboutMethodColParameter => 'Parameter';

  @override
  String get aboutMethodColValue => 'Value';

  @override
  String get aboutMethodViewpointName => 'Viewpoint';

  @override
  String get aboutMethodViewpointValue => 'Geocentric';

  @override
  String get aboutMethodPositionTypeName => 'Position type';

  @override
  String get aboutMethodPositionTypeValue =>
      'Apparent: light time, aberration, light deflection and nutation';

  @override
  String get aboutMethodReferenceFrameName => 'Reference frame';

  @override
  String get aboutMethodReferenceFrameValue =>
      'Ecliptic and equinox of date (tropical), no extra precession correction';

  @override
  String get aboutMethodLunarNodeName => 'Lunar node';

  @override
  String get aboutMethodLunarNodeValue => 'Mean';

  @override
  String get aboutMethodTimeName => 'Time';

  @override
  String get aboutMethodTimeValue =>
      'Local time converted to UTC, then to terrestrial time (ΔT)';

  @override
  String get aboutMethodDateRangeName => 'Date range';

  @override
  String get aboutMethodDateRangeValue =>
      'The coverage of the packaged data files. Outside it, a message replaces the result';

  @override
  String get aboutMethodRetrogradeName => 'Retrograde';

  @override
  String get aboutMethodRetrogradeValue =>
      'By the sign of the speed from the ephemeris';

  @override
  String get aboutGannTitle => 'Gann method';

  @override
  String get aboutGannText =>
      '1 sits in the center, 2 to its left, and the spiral continues clockwise. The angle is measured from the axis of cell 2.';

  @override
  String get aboutLicensesTitle => 'Open-source licenses';

  @override
  String get aboutLicensesSwissNote =>
      'Swiss Ephemeris is used under the GNU Affero General Public License. The source code of this app is published at github.com/yoadazani/zodiann.';

  @override
  String get crossingsExport => 'Export';

  @override
  String get crossingsExportSemantics => 'Export the degree crossings';

  @override
  String get crossingsExportXlsx => 'Export to Excel';

  @override
  String get crossingsExportSheetName => 'Degree crossings';

  @override
  String get xlsSheetSquare => 'Square';

  @override
  String get xlsSheetCellList => 'Cell list';

  @override
  String get xlsSheetDetails => 'Details';

  @override
  String get xlsHeaderNumber => 'Number';

  @override
  String get xlsHeaderSquare => 'Square';

  @override
  String get xlsHeaderDate => 'Date';

  @override
  String get xlsHeaderWeekday => 'Day';

  @override
  String get xlsHeaderTime => 'Time';

  @override
  String get xlsHeaderHighlight => 'Highlight';

  @override
  String get xlsHeaderPosition => 'Position';

  @override
  String get xlsWeekdaySunday => 'Sunday';

  @override
  String get xlsWeekdayMonday => 'Monday';

  @override
  String get xlsWeekdayTuesday => 'Tuesday';

  @override
  String get xlsWeekdayWednesday => 'Wednesday';

  @override
  String get xlsWeekdayThursday => 'Thursday';

  @override
  String get xlsWeekdayFriday => 'Friday';

  @override
  String get xlsWeekdaySaturday => 'Saturday';

  @override
  String get xlsStepHoursLabel => 'Step (hours)';

  @override
  String get xlsSquareHint =>
      'Change the amber center cell to move the square.';

  @override
  String get xlsAnchorPrompt => 'Change here';

  @override
  String get xlsErrorTitle => 'Not allowed';

  @override
  String get xlsNumberError => 'Enter a number.';

  @override
  String get xlsDateError => 'Enter a valid date.';

  @override
  String get xlsDateTimeError => 'Enter a valid date and time.';

  @override
  String get xlsStepHoursError => 'Enter a whole number of hours from 1 to 24.';

  @override
  String get xlsDetailsTodayCell => 'Today\'s cell';

  @override
  String xlsDetailsTodayPosition(String square) {
    return 'Today\'s position in the $square sheet';
  }

  @override
  String get xlsDetailsSpiralLabel => 'Spiral direction';

  @override
  String get xlsDetailsAngleRuleLabel => 'How the angle is measured';

  @override
  String get xlsDetailsCreated => 'Created';

  @override
  String get xlsDetailsReadingNoteLabel => 'Reading note';

  @override
  String get xlsDetailsTodayNotInSquare => 'Not in this square';

  @override
  String get xlsDetailsTodayNotApplicable => 'Numbers mode has no today';

  @override
  String get xlsDetailsSpiral =>
      'Starts west of the center and runs clockwise.';

  @override
  String get xlsDetailsReadingNote =>
      'Fill colors, rings and angles belong to a cell\'s position, not to its value. Changing the Anchor changes the values, the dates and today\'s mark, not the geometry.';

  @override
  String get xlsDetailsLimitReExportLabel => 'Changing size or mode';

  @override
  String get xlsDetailsLimitReExport =>
      'The size and the mode can\'t be changed inside this file. Export again from the app to change them.';

  @override
  String get xlsDetailsLimitNoTimeZoneLabel => 'No time zone';

  @override
  String get xlsDetailsLimitNoTimeZone =>
      'This file has no time zone. On days when the clock jumps for daylight saving, a cell may show a different hour than the app.';

  @override
  String get exportErrorAnchorBefore1900 =>
      'Export failed: dates before 1900 can\'t be exported. Choose a later anchor date and try again.';
}
