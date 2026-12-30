// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'zodiann_localizations_en.dart';
import 'zodiann_localizations_he.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ZodiannLocalizations
/// returned by `ZodiannLocalizations.of(context)`.
///
/// Applications need to include `ZodiannLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/zodiann_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ZodiannLocalizations.localizationsDelegates,
///   supportedLocales: ZodiannLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the ZodiannLocalizations.supportedLocales
/// property.
abstract class ZodiannLocalizations {
  ZodiannLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ZodiannLocalizations of(BuildContext context) {
    return Localizations.of<ZodiannLocalizations>(
      context,
      ZodiannLocalizations,
    )!;
  }

  static const LocalizationsDelegate<ZodiannLocalizations> delegate =
      _ZodiannLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('he'),
  ];

  /// The app name: window and task-switcher title. Not translated (design kit: app: 'Zodiann' in both languages).
  ///
  /// In en, this message translates to:
  /// **'Zodiann'**
  String get appTitle;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Aries'**
  String get signAries;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Taurus'**
  String get signTaurus;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Gemini'**
  String get signGemini;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Cancer'**
  String get signCancer;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Leo'**
  String get signLeo;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Virgo'**
  String get signVirgo;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Libra'**
  String get signLibra;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Scorpio'**
  String get signScorpio;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Sagittarius'**
  String get signSagittarius;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Capricorn'**
  String get signCapricorn;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Aquarius'**
  String get signAquarius;

  /// Zodiac sign name (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Pisces'**
  String get signPisces;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get bodySun;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Moon'**
  String get bodyMoon;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Mercury'**
  String get bodyMercury;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Venus'**
  String get bodyVenus;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Mars'**
  String get bodyMars;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Jupiter'**
  String get bodyJupiter;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Saturn'**
  String get bodySaturn;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Uranus'**
  String get bodyUranus;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Neptune'**
  String get bodyNeptune;

  /// Body name (L-9). Hebrew per tradition; outer planets per the L10-013 exception (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Pluto'**
  String get bodyPluto;

  /// The mean ascending lunar node (L-9). Hebrew per tradition (D20, L10-013).
  ///
  /// In en, this message translates to:
  /// **'Mean node'**
  String get bodyNode;

  /// Aspect name (L-9). Hebrew per the L10-013 decision (the design's names).
  ///
  /// In en, this message translates to:
  /// **'Conjunction'**
  String get aspectConjunction;

  /// Aspect name (L-9). Hebrew per the L10-013 decision (the design's names).
  ///
  /// In en, this message translates to:
  /// **'Sextile'**
  String get aspectSextile;

  /// Aspect name (L-9). Hebrew per the L10-013 decision (the design's names).
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get aspectSquare;

  /// Aspect name (L-9). Hebrew per the L10-013 decision (the design's names).
  ///
  /// In en, this message translates to:
  /// **'Trine'**
  String get aspectTrine;

  /// Aspect name (L-9). Hebrew per the L10-013 decision (the design's names).
  ///
  /// In en, this message translates to:
  /// **'Opposition'**
  String get aspectOpposition;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'west'**
  String get directionWest;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'north-west'**
  String get directionNorthWest;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'north'**
  String get directionNorth;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'north-east'**
  String get directionNorthEast;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'east'**
  String get directionEast;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'south-east'**
  String get directionSouthEast;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'south'**
  String get directionSouth;

  /// Compass direction of a square cell from the centre, used mid-sentence ('Axis, west'), so lower case in English (L-9).
  ///
  /// In en, this message translates to:
  /// **'south-west'**
  String get directionSouthWest;

  /// Top-bar title of the Zodiac wheel screen (NAV-1; kit.js wheel).
  ///
  /// In en, this message translates to:
  /// **'Zodiac wheel'**
  String get screenWheelTitle;

  /// Top-bar subtitle of the Zodiac wheel screen (kit.js wheelSub).
  ///
  /// In en, this message translates to:
  /// **'Tropical geocentric positions'**
  String get screenWheelSubtitle;

  /// Top-bar title of the Gann Square of Nine screen (kit.js square).
  ///
  /// In en, this message translates to:
  /// **'Gann Square of Nine'**
  String get screenSquareTitle;

  /// Top-bar subtitle of the Square screen (kit.js squareSub).
  ///
  /// In en, this message translates to:
  /// **'Spiral, angles and highlights'**
  String get screenSquareSubtitle;

  /// Top-bar title of the Saved squares screen (kit.js saved).
  ///
  /// In en, this message translates to:
  /// **'Saved squares'**
  String get screenSavedTitle;

  /// Top-bar subtitle of the Saved squares screen (kit.js savedSub).
  ///
  /// In en, this message translates to:
  /// **'Stored on this device'**
  String get screenSavedSubtitle;

  /// Top-bar title of the Settings screen (kit.js settings).
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get screenSettingsTitle;

  /// Top-bar subtitle of the Settings screen (kit.js settingsSub).
  ///
  /// In en, this message translates to:
  /// **'Language, theme, orbs and defaults'**
  String get screenSettingsSubtitle;

  /// Title of the Language and region panel on the Settings screen (kit.js langRegion).
  ///
  /// In en, this message translates to:
  /// **'Language and region'**
  String get settingsPanelLanguageRegion;

  /// Title of the Appearance panel on the Settings screen (kit.js appearance).
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsPanelAppearance;

  /// Title of the Square defaults panel on the Settings screen (kit.js sqDefaults).
  ///
  /// In en, this message translates to:
  /// **'Square defaults'**
  String get settingsPanelSquareDefaults;

  /// Title of the Your data panel on the Settings screen (kit.js data).
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get settingsPanelYourData;

  /// Title of the Wheel and computation panel on the Settings screen (kit.js wheelSettings).
  ///
  /// In en, this message translates to:
  /// **'Wheel and computation'**
  String get settingsPanelWheelComputation;

  /// Label of the language row in the Language and region panel; also the screen-reader name of its System, Hebrew, English control (kit.js language).
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageLabel;

  /// Language option that follows the device language (kit.js system).
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsLanguageSystem;

  /// Language option for Hebrew, always written in Hebrew, in both languages (the mock).
  ///
  /// In en, this message translates to:
  /// **'עברית'**
  String get settingsLanguageHebrew;

  /// Language option for English, always written in English, in both languages (the mock).
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// Label of the date-order row in the Language and region panel; also the screen-reader name of its control (kit.js dateOrder).
  ///
  /// In en, this message translates to:
  /// **'Date order in English'**
  String get settingsDateOrderLabel;

  /// Hint under the date-order row: Hebrew ignores the setting (L-12; in the mock only, the Hebrew text approved by the owner 2026-12-30).
  ///
  /// In en, this message translates to:
  /// **'Hebrew always uses day.month.year'**
  String get settingsDateOrderHint;

  /// Date-order option: day, month, year (kit.js dmy).
  ///
  /// In en, this message translates to:
  /// **'Day/month/year'**
  String get settingsDateOrderDmy;

  /// Date-order option: month, day, year (kit.js mdy).
  ///
  /// In en, this message translates to:
  /// **'Month/day/year'**
  String get settingsDateOrderMdy;

  /// Label of the read-only time-format row (kit.js timeFormat).
  ///
  /// In en, this message translates to:
  /// **'Time format'**
  String get settingsTimeFormatLabel;

  /// Value of the time-format row: times are 24-hour in both languages (L-13; kit.js h24).
  ///
  /// In en, this message translates to:
  /// **'24-hour, in both languages'**
  String get settingsTimeFormatValue;

  /// Label of the read-only time-zone row (kit.js timeZone).
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get settingsTimeZoneLabel;

  /// Hint under the time-zone row (in the mock only; the Hebrew text approved by the owner 2026-12-30).
  ///
  /// In en, this message translates to:
  /// **'4-hour steps are measured in absolute time'**
  String get settingsTimeZoneHint;

  /// Value of the time-zone row (kit.js deviceTz, whose fixed text is the example). {zone} is the IANA name, {offset} the offset in force now; the caller isolates both left to right.
  ///
  /// In en, this message translates to:
  /// **'Device, {zone} ({offset})'**
  String settingsTimeZoneValue(String zone, String offset);

  /// The same value when the device does not report a zone name (the Hebrew text approved by the owner 2026-12-30).
  ///
  /// In en, this message translates to:
  /// **'Device ({offset})'**
  String settingsTimeZoneValueNoName(String offset);

  /// Label of the theme row in the Appearance panel; also the screen-reader name of its System, Dark, Light control (kit.js theme).
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeLabel;

  /// Theme option that follows the device's light or dark setting (kit.js system).
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// Theme option that always uses the dark theme (kit.js dark).
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// Theme option that always uses the light theme (kit.js light).
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// Label of the read-only reduced-motion row in the Appearance panel (kit.js motionPref).
  ///
  /// In en, this message translates to:
  /// **'Reduced motion'**
  String get settingsReducedMotionLabel;

  /// Hint under the reduced-motion row: what reduced motion does (settings.html).
  ///
  /// In en, this message translates to:
  /// **'Playback and automatic rotation jump without animation'**
  String get settingsReducedMotionHint;

  /// Read-only value of the reduced-motion row: the app does not override the device's accessibility setting (kit.js motionPrefV, NFR-X6).
  ///
  /// In en, this message translates to:
  /// **'Follows the system setting'**
  String get settingsReducedMotionValue;

  /// Label of the default-mode row in the Square defaults panel (kit.js defMode).
  ///
  /// In en, this message translates to:
  /// **'Default mode'**
  String get settingsSquareModeLabel;

  /// Default-mode option: numbers (kit.js numbers).
  ///
  /// In en, this message translates to:
  /// **'Numbers'**
  String get settingsSquareModeNumbers;

  /// Default-mode option: dates (kit.js dates).
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get settingsSquareModeDates;

  /// Default-mode option: date and time (kit.js datetime).
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get settingsSquareModeDateTime;

  /// Label of the default-size row in the Square defaults panel (kit.js defSize).
  ///
  /// In en, this message translates to:
  /// **'Default size'**
  String get settingsSquareSizeLabel;

  /// Label of the step row in the Square defaults panel (kit.js stepHours).
  ///
  /// In en, this message translates to:
  /// **'Step in date and time mode'**
  String get settingsSquareStepLabel;

  /// The step row's value and the stepper's text: whole hours (kit.js stepHoursV is the 4 hours case; the singular are not in the kit, approved by the product owner 2026-12-21; ZOD-SET-004).
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{1 hour} other{{hours} hours}}'**
  String settingsSquareStepValue(int hours);

  /// Screen-reader label of the step stepper's minus button; not kit.js copy (product owner 2026-12-21; ZOD-SET-004).
  ///
  /// In en, this message translates to:
  /// **'Decrease step by one hour'**
  String get settingsSquareStepDecrease;

  /// Screen-reader label of the step stepper's plus button; not kit.js copy (product owner 2026-12-21; ZOD-SET-004).
  ///
  /// In en, this message translates to:
  /// **'Increase step by one hour'**
  String get settingsSquareStepIncrease;

  /// Top-bar title of the About and sources screen (kit.js about).
  ///
  /// In en, this message translates to:
  /// **'About and sources'**
  String get screenAboutTitle;

  /// Top-bar subtitle of the About screen (kit.js aboutSub).
  ///
  /// In en, this message translates to:
  /// **'Version, sources and method'**
  String get screenAboutSubtitle;

  /// Accessibility label of the top bar's hamburger button (NAV-1, NAV-6; kit.js openMenu).
  ///
  /// In en, this message translates to:
  /// **'Open menu'**
  String get openMenu;

  /// Spoken state of the top bar's hamburger (NAV-6); not kit.js copy (ZOD-NAV-004).
  ///
  /// In en, this message translates to:
  /// **'collapsed'**
  String get menuCollapsed;

  /// Spoken state of the top bar's hamburger (NAV-6); not kit.js copy (ZOD-NAV-004).
  ///
  /// In en, this message translates to:
  /// **'expanded'**
  String get menuExpanded;

  /// Square screen top-bar action: save the square (kit.js save).
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// Square screen top-bar action: export to an Excel file (kit.js exportXlsx).
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get actionExportXlsx;

  /// Square screen: the Excel item of the menu the Export action opens (ZOD-XLS-014). The action itself is actionExportXlsx.
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get actionExportMenuXlsx;

  /// Screen-reader hint on the Square screen's Export action: it opens a menu of export formats (ZOD-XLS-014).
  ///
  /// In en, this message translates to:
  /// **'Export options'**
  String get actionExportMenuHint;

  /// Wheel screen: the label of the top-bar Export action, which opens a menu of image formats (ZOD-XLS-015). The Square screen's action is actionExportXlsx.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get actionExport;

  /// The item of the Export menu that exports an image of the screen's main panel as a PNG file (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Export image (PNG)'**
  String get actionExportMenuImagePng;

  /// The item of the Export menu that exports an image of the screen's main panel as a one-page PDF file (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get actionExportMenuPdf;

  /// Title of the dialog that asks which theme the exported image is drawn in (ZOD-XLS-015); also its screen-reader label for the choice.
  ///
  /// In en, this message translates to:
  /// **'Export theme'**
  String get exportThemeTitle;

  /// Line under the title of the export theme dialog (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Choose how the image looks, whatever the app is showing.'**
  String get exportThemeMessage;

  /// The light choice of the export theme dialog (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get exportThemeLight;

  /// The dark choice of the export theme dialog (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get exportThemeDark;

  /// The button that confirms the export theme dialog and starts the export (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportThemeConfirm;

  /// The button that closes the export theme dialog without exporting (ZOD-XLS-015).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get exportThemeCancel;

  /// Accessibility label of the drawer's close button (NAV-2). Not in kit.js (the kit draws the button unlabelled): an intentional, documented exception to the kit.js-only copy rule (product-owner decision 2026-11-17), mirroring openMenu.
  ///
  /// In en, this message translates to:
  /// **'Close menu'**
  String get closeMenu;

  /// Drawer group label above the two instruments (kit.js tools; D17).
  ///
  /// In en, this message translates to:
  /// **'Analysis'**
  String get drawerGroupAnalysis;

  /// Drawer group label above Saved, Settings and About (kit.js library; D17).
  ///
  /// In en, this message translates to:
  /// **'Library and app'**
  String get drawerGroupLibrary;

  /// Drawer item description of the Zodiac wheel (NAV-3; kit.js wheelDesc).
  ///
  /// In en, this message translates to:
  /// **'Planet positions, aspects and degree crossings'**
  String get drawerDescWheel;

  /// Drawer item description of the Gann Square of Nine (NAV-3; kit.js squareDesc).
  ///
  /// In en, this message translates to:
  /// **'Numbers, days or 4-hour blocks on the spiral'**
  String get drawerDescSquare;

  /// Drawer item description of Saved squares (NAV-3; kit.js savedDesc).
  ///
  /// In en, this message translates to:
  /// **'Return to squares you named'**
  String get drawerDescSaved;

  /// Drawer item description of Settings (NAV-3; kit.js settingsDesc).
  ///
  /// In en, this message translates to:
  /// **'Language, theme, orbs, defaults'**
  String get drawerDescSettings;

  /// Drawer item description of About and sources (NAV-3; kit.js aboutDesc).
  ///
  /// In en, this message translates to:
  /// **'Computation sources and method'**
  String get drawerDescAbout;

  /// Drawer footer: the app version (kit.js version). The app supplies the number; the drawer owns no version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String drawerVersion(String version);

  /// Drawer footer: the privacy line (kit.js offline; DATA-7/8).
  ///
  /// In en, this message translates to:
  /// **'All data stays on this device'**
  String get drawerOffline;

  /// Shown when a requested moment is outside the supported range, 1900 to 2100 (R-2, NFR-R2; ZOD-FND-011). The user chose a date the product does not support. The caller supplies both bounds already formatted for the language and date-order setting. Not copied from kit.js: an owner-approved exception, 2026-11-25.
  ///
  /// In en, this message translates to:
  /// **'This date is outside the supported range ({start} to {end}). Choose a date within it.'**
  String rangeOutsideSupported(String start, String end);

  /// Shown when the ephemeris data is missing for a date inside the supported range (R-2; ZOD-FND-011): a defect, never hidden and never replaced by a lower-accuracy position. Not for dates outside the supported range (use rangeOutsideSupported). Not copied from kit.js: an owner-approved exception, 2026-11-25.
  ///
  /// In en, this message translates to:
  /// **'Position data for this date is not available on this device.'**
  String get rangeDataUnavailable;

  /// Wheel banner when delta T is a forecast, so the Moon is less accurate (R-2; ZOD-NFR-017). English is the kit text (components.html banner example). Hebrew approved by the owner, 2026-12-16.
  ///
  /// In en, this message translates to:
  /// **'Dates this far ahead use a forecast of ΔT, so the Moon\'s position is less accurate.'**
  String get deltaTForecastBanner;

  /// Red banner under the top bar when local storage is blocked or unusable (NFR-R1; ZOD-NFR-014). Also shown for a database written by a newer app version. Not in kit.js: Hebrew approved by the owner, 2026-12-17.
  ///
  /// In en, this message translates to:
  /// **'Storage isn\'t available on this device, so changes can\'t be saved. The app keeps working, but your changes will be lost when you close it.'**
  String get storageUnavailableBanner;

  /// Red banner under the top bar when the device is out of storage space (NFR-R1; ZOD-NFR-014). Not in kit.js: Hebrew approved by the owner, 2026-12-17.
  ///
  /// In en, this message translates to:
  /// **'This device is out of storage space, so changes can\'t be saved. The app keeps working, but your changes will be lost when you close it.'**
  String get storageFullBanner;

  /// Wheel readout heading over the position under the pointer (kit.js underPointer; ZOD-WHL-009).
  ///
  /// In en, this message translates to:
  /// **'Under the pointer'**
  String get underPointer;

  /// Wheel readout heading over the bodies near the pointer (kit.js within3; ZOD-WHL-009). The 3 is the orb of WH-7.
  ///
  /// In en, this message translates to:
  /// **'Within 3° of the pointer'**
  String get withinPointerOrb;

  /// Aspect legend row naming two aspects that share a colour, e.g. Sextile, Trine (kit.js: the two names joined by a comma; ZOD-WHL-008).
  ///
  /// In en, this message translates to:
  /// **'{first}, {second}'**
  String aspectLegendPair(String first, String second);

  /// Wheel drag mode segment (kit.js rotate; ZOD-WHL-010, WH-9).
  ///
  /// In en, this message translates to:
  /// **'Rotate wheel'**
  String get wheelDragRotate;

  /// Wheel drag mode segment (kit.js changeDate; ZOD-WHL-010, WH-9). ZOD-WHL-011 uses it.
  ///
  /// In en, this message translates to:
  /// **'Change date'**
  String get wheelDragChangeDate;

  /// Hint beside the drag mode control in rotate-wheel mode (kit.js rotateHint; ZOD-WHL-010).
  ///
  /// In en, this message translates to:
  /// **'Drag to turn the wheel. Time stays fixed.'**
  String get wheelDragRotateHint;

  /// Hint beside the drag mode control in change-date mode (inline in wheel.html, not in kit.js; ZOD-WHL-010). ZOD-WHL-011 uses it.
  ///
  /// In en, this message translates to:
  /// **'Drag counterclockwise to move time forward, one degree per day.'**
  String get wheelDragChangeDateHint;

  /// The spoken name of the wheel, read before its value. Worded apart from the screen title so the two do not share a label. Not in the kit (ZOD-WHL-013).
  ///
  /// In en, this message translates to:
  /// **'Zodiac wheel, pointer position'**
  String get wheelSemanticsLabel;

  /// The spoken position under the wheel's pointer: the sign name, then the whole degree and the minute. Words, not the degree and minute marks, which a screen reader speaks badly. Not in the kit (ZOD-WHL-013).
  ///
  /// In en, this message translates to:
  /// **'{sign}, degree {degree}, minute {minute}'**
  String wheelSemanticsValue(String sign, int degree, int minute);

  /// Screen-reader action on the wheel: one degree counterclockwise, as the Left arrow key does (WH-10). Not in the kit (ZOD-WHL-013).
  ///
  /// In en, this message translates to:
  /// **'Turn 1 degree counterclockwise'**
  String get wheelActionCcw1;

  /// Screen-reader action on the wheel: ten degrees counterclockwise, as Shift and the Left arrow key do (WH-10). Not in the kit (ZOD-WHL-013).
  ///
  /// In en, this message translates to:
  /// **'Turn 10 degrees counterclockwise'**
  String get wheelActionCcw10;

  /// Screen-reader action on the wheel: one degree clockwise, as the Right arrow key does (WH-10). Not in the kit (ZOD-WHL-013).
  ///
  /// In en, this message translates to:
  /// **'Turn 1 degree clockwise'**
  String get wheelActionCw1;

  /// Screen-reader action on the wheel: ten degrees clockwise, as Shift and the Right arrow key do (WH-10). Not in the kit (ZOD-WHL-013).
  ///
  /// In en, this message translates to:
  /// **'Turn 10 degrees clockwise'**
  String get wheelActionCw10;

  /// A line under the wheel when the position of one or more bodies could not be computed for the shown moment; {bodies} is their names, comma separated. Not in the kit: a design gap, no reference shows it (ZOD-WHL-014, D10).
  ///
  /// In en, this message translates to:
  /// **'No position for {bodies}'**
  String wheelPositionsUnavailable(String bodies);

  /// Label of the Time panel's date-and-time field (kit.js dateTime; ZOD-WHL-014).
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get wheelTimeDateTime;

  /// The Time panel's button that shows the current moment (kit.js now; ZOD-WHL-014).
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get wheelTimeNow;

  /// Title of the wheel screen's Time panel (kit.js time; ZOD-WHL-025).
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get wheelTimeTitle;

  /// Title of the wheel screen's Positions panel (kit.js positions; ZOD-WHL-025).
  ///
  /// In en, this message translates to:
  /// **'Positions'**
  String get wheelPositionsTitle;

  /// The Positions panel's meta: how many bodies the table lists (kit.js positionsMeta, '11 bodies'; ZOD-WHL-025). No singular: the table always lists the eleven bodies.
  ///
  /// In en, this message translates to:
  /// **'{count} bodies'**
  String wheelPositionsCount(int count);

  /// Screen-reader action on the date-and-time field that opens the date and time pickers. Not in the kit: the kit's calendar icon is decoration (ZOD-WHL-014, owner decision).
  ///
  /// In en, this message translates to:
  /// **'Open the calendar'**
  String get wheelTimeOpenPicker;

  /// The device time zone at the end of the Time panel's transport row (kit.js localTz, whose fixed text is the example). {zone} is the IANA name, {offset} the offset at the shown moment; the caller isolates both left to right (ZOD-WHL-014).
  ///
  /// In en, this message translates to:
  /// **'Device time, {zone} ({offset})'**
  String wheelTimeZoneDevice(String zone, String offset);

  /// The same label when the device does not report a zone name (ZOD-WHL-014).
  ///
  /// In en, this message translates to:
  /// **'Device time ({offset})'**
  String wheelTimeZoneDeviceNoName(String offset);

  /// Under the date-and-time field when the text is not a real date and time (NFR-R2; ZOD-WHL-014). {example} is a valid value in the language's format. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'Enter the date and time like {example}, in 24-hour time.'**
  String wheelTimeErrorFormat(String example);

  /// Under the date-and-time field when the time falls in the hour a clock change skips (NFR-A3; ZOD-WHL-014). Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'That time does not exist in your time zone, because the clock changes then. Choose another time.'**
  String get wheelTimeErrorSkipped;

  /// Column heading: the body (glyph and name). The positions table and the degree crossings table (kit.js body; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get tableColumnBody;

  /// Column heading: the zodiac sign (kit.js sign; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Sign'**
  String get tableColumnSign;

  /// Column heading: the degree and minute in the sign (kit.js position; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get tableColumnPosition;

  /// Column heading: direct or retrograde (kit.js motion; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Motion'**
  String get tableColumnMotion;

  /// A body that is not retrograde (kit.js direct; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get motionDirect;

  /// A retrograde body, written after the retrograde mark (kit.js retro; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Retrograde'**
  String get motionRetrograde;

  /// The mean lunar node's fixed retrograde state, written after the retrograde mark (kit.js mean; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'Mean'**
  String get motionMean;

  /// Spoken text for a body whose position could not be computed, in its row of the positions table (not in the kit; ZOD-WHL-018).
  ///
  /// In en, this message translates to:
  /// **'No position'**
  String get wheelPositionNone;

  /// The label of the Time panel step-size control.
  ///
  /// In en, this message translates to:
  /// **'Step'**
  String get wheelTimeStep;

  /// Step-size option: one hour.
  ///
  /// In en, this message translates to:
  /// **'Hour'**
  String get wheelTimeStepHour;

  /// Step-size option: one day (24 hours).
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get wheelTimeStepDay;

  /// Step-size option: one week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get wheelTimeStepWeek;

  /// Step-size option: thirty days.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get wheelTimeStepThirtyDays;

  /// The accessible name of the Time panel's button that steps time backward.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get wheelTimeStepBack;

  /// The accessible name of the Time panel's button that steps time forward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get wheelTimeStepForward;

  /// The accessible name of the Time panel's play button when playback is stopped.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get wheelTimePlay;

  /// The accessible name of the Time panel's play button while playback is running.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get wheelTimePause;

  /// The spoken name of a row of the positions table, which turns the wheel until that body is under the pointer; {body} is its name. Not in the kit (ZOD-WHL-019).
  ///
  /// In en, this message translates to:
  /// **'Rotate wheel to {body}'**
  String wheelSnapToBody(String body);

  /// Label of the degree-crossings filter's first date (kit.js from; ZOD-WHL-020).
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get crossingsFilterFrom;

  /// Label of the degree-crossings filter's last date (kit.js to).
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get crossingsFilterTo;

  /// Label of the degree-crossings filter's degree-within-sign field (kit.js degree).
  ///
  /// In en, this message translates to:
  /// **'Degree'**
  String get crossingsFilterDegree;

  /// The default choice of the degree-crossings body filter (kit.js allButMoon; WH-20).
  ///
  /// In en, this message translates to:
  /// **'All except the Moon'**
  String get crossingsFilterAllButMoon;

  /// The default choice of the degree-crossings sign filter (kit.js anySign).
  ///
  /// In en, this message translates to:
  /// **'Any sign'**
  String get crossingsFilterAnySign;

  /// Under a degree-crossings date field when the text is not a real date (NFR-R2). {example} is a valid value in the language's format. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'Enter a date like {example}.'**
  String crossingsErrorDateFormat(String example);

  /// Under the degree-crossings To field when it is earlier than From (NFR-R2). {from} is the From date. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'To is before From. Choose {from} or later.'**
  String crossingsErrorEndBeforeStart(String from);

  /// Under the degree-crossings To field when the range is longer than the limit (WH-16, NFR-R2). {latest} is the last accepted To date. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'The range can be at most {days} days. Choose {latest} or earlier.'**
  String crossingsErrorTooLong(int days, String latest);

  /// Column heading of the degree-crossings table (kit.js localDateTime; ZOD-WHL-021).
  ///
  /// In en, this message translates to:
  /// **'Local date and time'**
  String get crossingsColumnDateTime;

  /// Second line of a degree-crossings list row (wheel.html .xrow .what). The arrow is part of the translation: it does not mirror by itself.
  ///
  /// In en, this message translates to:
  /// **'{body} → {sign}'**
  String crossingsRowMove(String body, String sign);

  /// Spoken action of a degree-crossings row, read with the row's date, body, sign and degree. Not in the kit (ZOD-WHL-022).
  ///
  /// In en, this message translates to:
  /// **'Show on wheel'**
  String get crossingsShowOnWheel;

  /// Title of the degree-crossings panel (kit.js crossings; ZOD-WHL-021).
  ///
  /// In en, this message translates to:
  /// **'Degree crossings'**
  String get crossingsTitle;

  /// Panel counter: how many crossings match, also when not all are listed (kit.js crossingsCount; WH-17). The singular is not in the kit: an owner-approved exception, 2026-12-07.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 crossing} other{{count} crossings}}'**
  String crossingsCount(int count);

  /// In place of the degree-crossings rows while they are computed. Not in the kit: an owner-approved exception, 2026-12-07 (ZOD-WHL-021).
  ///
  /// In en, this message translates to:
  /// **'Computing crossings…'**
  String get crossingsComputing;

  /// The progress toast shown while a long degree-crossings search runs (NFR-P3, ZOD-NFR-001). {percent} is how much is done, 0 to 100.
  ///
  /// In en, this message translates to:
  /// **'Computing crossings… {percent}%'**
  String crossingsComputingToast(int percent);

  /// The action of the progress toast that stops the degree-crossings search (kit.js toast Stop; ZOD-NFR-001).
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get crossingsStop;

  /// The toast that stays after the user stopped the degree-crossings search (ZOD-NFR-001).
  ///
  /// In en, this message translates to:
  /// **'Computation canceled. Change the filters or dates to compute again.'**
  String get crossingsCanceled;

  /// The accessible name of the action that closes a finished toast (ZOD-NFR-001).
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get toastDismiss;

  /// Export toast while the Excel file is built (EX-6; components sheet Feedback; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Preparing {name}'**
  String exportPreparing(String name);

  /// Export toast when the file is ready (EX-6; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Saved {name}'**
  String exportSaved(String name);

  /// The Share action of the saved export toast (EX-6, EX-7; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get exportShare;

  /// Export toast when the user closed the save step (EX-6; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Export canceled'**
  String get exportCanceled;

  /// Export error toast, storage full: cause and remedy (EX-6; components sheet Feedback; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Export failed: not enough storage space. Free some space and try again.'**
  String get exportErrorStorage;

  /// Export error toast, the square holds a value the file cannot (an anchor before 1900, a range past Excel's last date, an unsupported spiral): cause and remedy (EX-6; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Export failed: this square can\'t be written to an Excel file. Change its anchor or size and try again.'**
  String get exportErrorUnsupported;

  /// Export error toast, any other failure: cause and remedy (EX-6; ZOD-XLS-010).
  ///
  /// In en, this message translates to:
  /// **'Export failed: something went wrong while building the file. Try again.'**
  String get exportErrorUnexpected;

  /// In place of the rows when the search found none. Not in the kit: an owner-approved exception, 2026-12-07 (ZOD-WHL-021).
  ///
  /// In en, this message translates to:
  /// **'No crossings match these filters.'**
  String get crossingsNone;

  /// In place of the rows when the search failed (NFR-R2). Not in the kit: an owner-approved exception, 2026-12-07 (ZOD-WHL-021).
  ///
  /// In en, this message translates to:
  /// **'The crossings could not be computed.'**
  String get crossingsFailed;

  /// In place of the rows when the dates are rejected although supported, for example a day the time zone skipped. Not in the kit: an owner-approved exception, 2026-12-07 (ZOD-WHL-021).
  ///
  /// In en, this message translates to:
  /// **'These dates cannot be searched. Choose other dates.'**
  String get crossingsDatesNotSearchable;

  /// Label of the Square screen's mode field (kit.js mode; ZOD-SQR-001, SQ-1).
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get squareModeLabel;

  /// Mode segment: cell numbers (kit.js numbers; ZOD-SQR-001, SQ-1).
  ///
  /// In en, this message translates to:
  /// **'Numbers'**
  String get squareModeNumbers;

  /// Mode segment: one cell per day (kit.js dates; ZOD-SQR-001, SQ-1).
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get squareModeDates;

  /// Mode segment: one cell per block of hours (kit.js datetime; ZOD-SQR-001, SQ-1).
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get squareModeDateTime;

  /// Label of the Square screen's anchor field (kit.js anchor; ZOD-SQR-002, SQ-5).
  ///
  /// In en, this message translates to:
  /// **'Anchor'**
  String get squareAnchorLabel;

  /// Button beside the anchor field in dates mode: sets the anchor to today at 00:00 (kit.js anchorToday; ZOD-SQR-002, SQ-5).
  ///
  /// In en, this message translates to:
  /// **'Anchor to today'**
  String get squareAnchorToday;

  /// Button beside the anchor field in date and time mode: sets the anchor to the current minute (kit.js anchorNow; ZOD-SQR-002, SQ-5).
  ///
  /// In en, this message translates to:
  /// **'Anchor to now'**
  String get squareAnchorNow;

  /// Screen-reader action on the anchor field that opens the date (and time) pickers. Not in the kit: the kit's icon is decoration (ZOD-SQR-002, owner decision, as the wheel's wheelTimeOpenPicker).
  ///
  /// In en, this message translates to:
  /// **'Open the calendar'**
  String get squareAnchorOpenPicker;

  /// Under the anchor field in dates mode when the text is not a real date (NFR-R2; ZOD-SQR-002). {example} is a valid value in the language's format. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'Enter the date like {example}.'**
  String squareAnchorErrorDate(String example);

  /// Under the anchor field in date and time mode when the text is not a real date and time (NFR-R2; ZOD-SQR-002). {example} is a valid value in the language's format. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'Enter the date and time like {example}, in 24-hour time.'**
  String squareAnchorErrorDateTime(String example);

  /// Under the anchor field in date and time mode when the time falls in the hour a clock change skips (NFR-A3; ZOD-SQR-002). Same wording as wheelTimeErrorSkipped. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'That time does not exist in your time zone, because the clock changes then. Choose another time.'**
  String get squareAnchorErrorSkipped;

  /// Label above the Square screen's size control (kit.js size; ZOD-SQR-003, SQ-10).
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get squareSizeLabel;

  /// The size control's last segment: a custom cell count (kit.js custom; ZOD-SQR-003, SQ-10).
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get squareSizeCustom;

  /// Label of the Cells field beside the size control, editable only in Custom (kit.js cells; ZOD-SQR-003, SQ-10).
  ///
  /// In en, this message translates to:
  /// **'Cells'**
  String get squareCellsLabel;

  /// The line under the Square controls: the actual cell count and the dimensions (kit.js cellsLine, '289 cells, 17 × 17'; ZOD-SQR-003, SQ-10). No singular: a square has at least nine cells.
  ///
  /// In en, this message translates to:
  /// **'{count} cells, {side} × {side}'**
  String squareCellsSummary(int count, int side);

  /// Under the Cells field when the typed count is not a whole number from {min} to {max} (SQ-10, NFR-R2). {side} is the largest square's side. Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number of cells from {min} to {max} (the largest square is {side} × {side}).'**
  String squareCellsError(int min, int max, int side);

  /// Button in dates mode: sizes the square to hold today's cell, selects it and scrolls to it (kit.js showToday; ZOD-SQR-004, SQ-6).
  ///
  /// In en, this message translates to:
  /// **'Show up to today'**
  String get squareShowToday;

  /// Button in date-and-time mode: the same for the current moment's cell (kit.js showNow; ZOD-SQR-004, SQ-6).
  ///
  /// In en, this message translates to:
  /// **'Show up to now'**
  String get squareShowNow;

  /// Banner in dates mode when the anchor is after today, so nothing changes (components.html Feedback; ZOD-SQR-004, SQ-6).
  ///
  /// In en, this message translates to:
  /// **'The anchor is after today, so there is no today cell to show. Move the anchor back to see today.'**
  String get squareShowTodayAnchorAfter;

  /// Banner in date-and-time mode when the anchor is after the current moment, so nothing changes (ZOD-SQR-004, SQ-6). Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'The anchor is after now, so there is no current cell to show. Move the anchor back to see now.'**
  String get squareShowNowAnchorAfter;

  /// Banner in dates mode when today is beyond the largest square ({count} is the largest cell count, {side} its side; components.html Feedback; ZOD-SQR-004, SQ-6).
  ///
  /// In en, this message translates to:
  /// **'Today is more than {count} cells from the anchor. The square stopped at the largest size, {side} × {side}.'**
  String squareShowTodayTooFar(int count, int side);

  /// Banner in date-and-time mode when the current moment is beyond the largest square (ZOD-SQR-004, SQ-6). Not in the kit.
  ///
  /// In en, this message translates to:
  /// **'Now is more than {count} cells from the anchor. The square stopped at the largest size, {side} × {side}.'**
  String squareShowNowTooFar(int count, int side);

  /// The tag that marks today's cell, in the Square summary and cell details (kit.js tagToday; ZOD-SQR-009, SQ-7).
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get tagToday;

  /// Beside the Today tag: today's cell number (kit.js cell; ZOD-SQR-009, SQ-7).
  ///
  /// In en, this message translates to:
  /// **'Cell {cell}'**
  String squareTodayCellNumber(int cell);

  /// Tag of a cell on an axis (kit.js tagAxis). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Axis'**
  String get tagAxis;

  /// Tag of a cell on a diagonal (kit.js tagDiag). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Diagonal'**
  String get tagDiag;

  /// Tag of a cell on another multiple of 22.5° (kit.js tagEighth). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Eighth'**
  String get tagEighth;

  /// Tag of a cell with no highlight (kit.js tagNone). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'No highlight'**
  String get tagNone;

  /// Tag of the center cell (kit.js tagCenter). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get tagCenter;

  /// Cell details: the label above the cell number (kit.js cell). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Cell'**
  String get squareDetailsCell;

  /// Cell details row: the number squared (kit.js squared). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Squared'**
  String get squareDetailsSquared;

  /// Cell details row (kit.js root). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Square root'**
  String get squareDetailsRoot;

  /// Cell details row: the ring of the spiral (kit.js ring). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Ring'**
  String get squareDetailsRing;

  /// Cell details: the ring number and how many cells it has (kit.js ringCells). No singular: a ring has at least eight cells. ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{ring} ({cells} cells)'**
  String squareDetailsRingCells(int ring, int cells);

  /// Cell details row (kit.js angle). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Angle'**
  String get squareDetailsAngle;

  /// Cell details row (kit.js direction). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get squareDetailsDirection;

  /// Cell details row: steps from the center cell (kit.js offset). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Offset from center'**
  String get squareDetailsOffset;

  /// Cell details row: yes or no (kit.js mult45). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Multiple of 45°'**
  String get squareDetailsMultiple45;

  /// Cell details row: yes or no (kit.js mult225). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Multiple of 22.5°'**
  String get squareDetailsMultiple22Half;

  /// Cell details value (kit.js yes). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get squareDetailsYes;

  /// Cell details value (kit.js no). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get squareDetailsNo;

  /// Cell details direction of an axis cell; {direction} is a compass name (kit.js dirAxis). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Axis, {direction}'**
  String squareDirectionAxis(String direction);

  /// Cell details direction of a diagonal cell; {direction} is a compass name (kit.js dirDiag). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Diagonal, {direction}'**
  String squareDirectionDiagonal(String direction);

  /// Cell details direction of any other cell (kit.js dirBetween). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Between the axes and the diagonals'**
  String get squareDirectionBetween;

  /// Offset: columns left of the center (kit.js left). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{count} left'**
  String squareOffsetLeft(int count);

  /// Offset: columns right of the center (kit.js right). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{count} right'**
  String squareOffsetRight(int count);

  /// Offset: rows above the center (kit.js up). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{count} up'**
  String squareOffsetUp(int count);

  /// Offset: rows below the center (kit.js down). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{count} down'**
  String squareOffsetDown(int count);

  /// Offset in both directions: the left or right phrase, then the up or down phrase. ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{horizontal}, {vertical}'**
  String squareOffsetBoth(String horizontal, String vertical);

  /// Offset of the center cell (kit.js atCenter). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'At the center'**
  String get squareOffsetAtCenter;

  /// A compass direction as used in "… of the center" (Hebrew takes the adjective form, kit.js HE_ADJ). {direction} is a CompassDirection name. ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'{direction, select, west{west} northWest{north-west} north{north} northEast{north-east} east{east} southEast{south-east} south{south} southWest{south-west} other{}}'**
  String squareCompassTowards(String direction);

  /// Highlight sentence of an axis cell; {direction} is squareCompassTowards (kit.js lineAxis). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Blue: on the {angle}° axis, {direction} of the center'**
  String squareLineAxis(String angle, String direction);

  /// Highlight sentence of a diagonal cell; {direction} is squareCompassTowards (kit.js lineDiag). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Yellow: on the {angle}° diagonal, {direction} of the center'**
  String squareLineDiagonal(String angle, String direction);

  /// Highlight sentence of an eighth cell (kit.js lineEighth). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Gray: {angle}° is a multiple of 22.5°'**
  String squareLineEighth(String angle);

  /// Highlight sentence of a cell with no highlight (kit.js lineNone). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'Not highlighted: {angle}° is not a multiple of 22.5°'**
  String squareLineNone(String angle);

  /// Highlight sentence of the center cell (kit.js lineCenter). ZOD-SQR-012, SQ-17.
  ///
  /// In en, this message translates to:
  /// **'The center has no angle'**
  String get squareLineCenter;

  /// The letter of the compass label on the square's start (left) edge, after the degree (kit.js axW; ZOD-SQR-017).
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get squareAxisWest;

  /// The letter of the compass label on the square's top edge, after the degree (kit.js axN; ZOD-SQR-017).
  ///
  /// In en, this message translates to:
  /// **'N'**
  String get squareAxisNorth;

  /// The letter of the compass label on the square's end (right) edge, after the degree (kit.js axE; ZOD-SQR-017).
  ///
  /// In en, this message translates to:
  /// **'E'**
  String get squareAxisEast;

  /// The letter of the compass label on the square's bottom edge, after the degree (kit.js axS; ZOD-SQR-017).
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get squareAxisSouth;

  /// Phone only, above a square wider than the screen (kit.js scrollHint; ZOD-SQR-015, MASTER 8.1).
  ///
  /// In en, this message translates to:
  /// **'Swipe the square sideways'**
  String get squareScrollHint;

  /// intl date pattern of a full date with the weekday, 'Monday, 31 August 2026' (kit.js fmtLong; ZOD-SQR-013, SQ-18). A pattern, not shown text.
  ///
  /// In en, this message translates to:
  /// **'EEEE, d MMMM y'**
  String get longDatePattern;

  /// intl date pattern of the full date with the weekday when the English date order is month/day/year, 'Monday, August 31, 2026' (L-12; ZOD-L10-010). A pattern, not shown text.
  ///
  /// In en, this message translates to:
  /// **'EEEE, MMMM d, y'**
  String get longDatePatternMonthFirst;

  /// A full date followed by the 24-hour time, in date-and-time mode (kit.js fmtLong; ZOD-SQR-013).
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String squareDetailsDateTime(String date, String time);

  /// Cell details, dates mode: the distance from the anchor (kit.js daysAfter; ZOD-SQR-013, SQ-18). The singular is not in the kit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day after the anchor} other{{count} days after the anchor}}'**
  String squareDaysAfter(int count);

  /// Cell details, date-and-time mode: the distance from the anchor (kit.js hoursAfter; ZOD-SQR-013, SQ-18). The singular is not in the kit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour after the anchor} other{{count} hours after the anchor}}'**
  String squareHoursAfter(int count);

  /// Square legend: the axis swatch name (kit.js legendAxis; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Axes'**
  String get squareLegendAxis;

  /// Square legend: the angles of the axes (kit.js legendAxisV; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'0°, 90°, 180°, 270°'**
  String get squareLegendAxisAngles;

  /// Square legend: the diagonal swatch name (kit.js legendDiag; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Diagonals'**
  String get squareLegendDiagonal;

  /// Square legend: the angles of the diagonals (kit.js legendDiagV; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'45°, 135°, 225°, 315°'**
  String get squareLegendDiagonalAngles;

  /// Square legend: the eighths swatch name (kit.js legendEighth; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Eighths'**
  String get squareLegendEighth;

  /// Square legend: which angles are eighths (kit.js legendEighthV; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'other multiples of 22.5°'**
  String get squareLegendEighthAngles;

  /// Square legend: the center swatch name (kit.js legendCenter; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get squareLegendCenter;

  /// Square legend: the today swatch name (kit.js legendToday; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get squareLegendToday;

  /// Square legend: the selected swatch name (kit.js legendSel; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get squareLegendSelected;

  /// Square legend: how the angle is measured (kit.js legendHow; ZOD-SQR-018, SQ-22).
  ///
  /// In en, this message translates to:
  /// **'Angle = 45° × i ÷ k, where k is the ring and i counts steps clockwise from the axis of cell 2, west of the center.'**
  String get squareLegendAngleRule;

  /// Ends the screen-reader label of a square cell that is not selected; not kit.js copy (ZOD-SQR-011, product owner 2026-12-14).
  ///
  /// In en, this message translates to:
  /// **'not selected'**
  String get squareCellNotSelected;

  /// Label of the Export backup row in the Your data panel (kit.js backupExport).
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get settingsDataExportLabel;

  /// Hint of the Export backup row (kit.js backupHint).
  ///
  /// In en, this message translates to:
  /// **'One JSON file with your settings and saved squares'**
  String get settingsDataExportHint;

  /// Text of the Export button (kit.js export).
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get settingsDataExportButton;

  /// Label of the Import backup row (kit.js backupImport).
  ///
  /// In en, this message translates to:
  /// **'Import backup'**
  String get settingsDataImportLabel;

  /// Hint of the Import backup row (settings.html inline text).
  ///
  /// In en, this message translates to:
  /// **'Replaces settings and adds the squares from the file'**
  String get settingsDataImportHint;

  /// Text of the Import button (settings.html inline text).
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get settingsDataImportButton;

  /// Label of the Delete all data row (kit.js deleteAll).
  ///
  /// In en, this message translates to:
  /// **'Delete all data'**
  String get settingsDataDeleteLabel;

  /// Hint of the Delete all data row (kit.js deleteAllHint).
  ///
  /// In en, this message translates to:
  /// **'Removes settings and all saved squares from this device'**
  String get settingsDataDeleteHint;

  /// Text of the Delete button in the Your data panel (kit.js del).
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get settingsDataDeleteButton;

  /// Title of the delete-all-data confirmation dialog (settings.html inline text).
  ///
  /// In en, this message translates to:
  /// **'Delete all data?'**
  String get settingsDataDeleteDialogTitle;

  /// Message of the delete-all-data dialog; the mock's text without the saved-squares count (ZOD-SET-005).
  ///
  /// In en, this message translates to:
  /// **'Your settings and all saved squares will be removed from this device. This cannot be undone. Export a backup first if you may need them.'**
  String get settingsDataDeleteDialogMessage;

  /// Cancel button of the delete-all-data dialog (settings.html inline text).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get settingsDataDeleteCancel;

  /// Confirm button of the delete-all-data dialog (kit.js deleteAll).
  ///
  /// In en, this message translates to:
  /// **'Delete all data'**
  String get settingsDataDeleteConfirm;

  /// Saved squares head: how many squares are saved out of the cap (kit.js savedCount).
  ///
  /// In en, this message translates to:
  /// **'{count} of {max} saved'**
  String savedCount(int count, int max);

  /// Primary button in the Saved squares head (kit.js saveCurrent).
  ///
  /// In en, this message translates to:
  /// **'Save current square'**
  String get savedSave;

  /// A saved square row's Open button (kit.js open).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get savedOpen;

  /// Label over a saved square's last-updated date (kit.js updated).
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get savedUpdated;

  /// Accessibility label of a row's rename icon button.
  ///
  /// In en, this message translates to:
  /// **'Rename {name}'**
  String savedRename(String name);

  /// Accessibility label of a row's delete icon button.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String savedDelete(String name);

  /// Accessibility label of a row's overflow button on a phone.
  ///
  /// In en, this message translates to:
  /// **'More actions for {name}'**
  String savedMore(String name);

  /// Overflow menu item: rename a saved square (kit.js rename).
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get savedMenuRename;

  /// Overflow menu item: delete a saved square (kit.js del).
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get savedMenuDelete;

  /// A saved square's size in its meta line.
  ///
  /// In en, this message translates to:
  /// **'{side}×{side}'**
  String savedSizeMeta(int side);

  /// A saved square's size when it is not one of the presets (kit.js custom).
  ///
  /// In en, this message translates to:
  /// **'{side}×{side} (Custom)'**
  String savedSizeMetaCustom(int side);

  /// A saved square's anchor in its meta line (kit.js anchor); the date text comes from the app.
  ///
  /// In en, this message translates to:
  /// **'Anchor {anchor}'**
  String savedAnchorMeta(String anchor);

  /// Empty state title (components sheet).
  ///
  /// In en, this message translates to:
  /// **'No saved squares yet'**
  String get savedEmptyTitle;

  /// Empty state body (components sheet).
  ///
  /// In en, this message translates to:
  /// **'Build a square, then use Save to keep its mode, anchor and size here.'**
  String get savedEmptyBody;

  /// Empty state button that opens the Square screen (components sheet).
  ///
  /// In en, this message translates to:
  /// **'Open the Square of Nine'**
  String get savedEmptyAction;

  /// Shown instead of the list when reading the saved squares failed (ZOD-DAT-001, not in the mock).
  ///
  /// In en, this message translates to:
  /// **'Saved squares could not be read.'**
  String get savedLoadError;

  /// Button that reads the saved squares again after a failure (ZOD-DAT-001, not in the mock).
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get savedLoadRetry;

  /// Title of the dialog that names and saves the current square (components sheet "Save square"; ZOD-DAT-002).
  ///
  /// In en, this message translates to:
  /// **'Save square'**
  String get savedSaveDialogTitle;

  /// Message under the save dialog title (components sheet).
  ///
  /// In en, this message translates to:
  /// **'Saves the mode, anchor, size and highlights.'**
  String get savedSaveDialogMessage;

  /// Label of the name field in the save dialog.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get savedSaveNameLabel;

  /// Cancel button of the save dialog and of the phone's inline rename (ZOD-DAT-003).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get savedSaveCancel;

  /// Save button of the save dialog and of the inline rename on the Saved squares row (ZOD-DAT-003).
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get savedSaveConfirm;

  /// Error under the name field when the name is empty or only spaces (the save dialog, ZOD-DAT-002, and the inline rename, ZOD-DAT-003; not in the mock).
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get savedSaveNameRequired;

  /// Title of the message shown instead of the save dialog when 100 squares are saved (DATA-2; ZOD-DAT-002, not in the mock).
  ///
  /// In en, this message translates to:
  /// **'Saved squares are full'**
  String get savedSaveCapTitle;

  /// Message shown when the saved-squares cap is reached (DATA-2; ZOD-DAT-002, not in the mock).
  ///
  /// In en, this message translates to:
  /// **'You have saved the most squares allowed ({max}). Delete one to save another.'**
  String savedSaveCapMessage(int max);

  /// Button that closes the cap message (ZOD-DAT-002).
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get savedSaveCapOk;

  /// Title of the confirmation shown before a saved square is deleted (ZOD-DAT-004; not in the mock).
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String savedDeleteDialogTitle(String name);

  /// Message of the saved-square delete confirmation (ZOD-DAT-004).
  ///
  /// In en, this message translates to:
  /// **'This saved square will be removed from this device. This cannot be undone.'**
  String get savedDeleteDialogMessage;

  /// Cancel button of the saved-square delete confirmation (ZOD-DAT-004).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get savedDeleteCancel;

  /// Danger button that deletes the saved square (ZOD-DAT-004).
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get savedDeleteConfirm;

  /// Title of the confirmation shown after a backup file was checked and before anything is imported (ZOD-DAT-008; not in the mock).
  ///
  /// In en, this message translates to:
  /// **'Import this backup?'**
  String get settingsDataImportConfirmTitle;

  /// Body of the import confirmation: how many squares the file adds and that the settings are replaced (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No squares will be added} =1{1 square will be added} other{{count} squares will be added}}, and your current settings will be replaced. Your saved squares are kept.'**
  String settingsDataImportConfirmMessage(int count);

  /// Cancel button of the import confirmation (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get settingsDataImportCancel;

  /// Title of the message shown after a successful import (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Backup imported'**
  String get settingsDataImportDoneTitle;

  /// Body of the message shown after a successful import (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No squares were added} =1{1 square was added} other{{count} squares were added}}, and your settings were replaced.'**
  String settingsDataImportDoneMessage(int count);

  /// Title of the message shown when the chosen file is not a usable backup (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This file can\'t be imported'**
  String get settingsDataImportRejectedTitle;

  /// The file is not readable JSON text (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This file can\'t be read as a backup. Nothing was imported.'**
  String get settingsDataImportNotJson;

  /// The file is JSON but not a Zodiann backup (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This file is not a Zodiann backup. Nothing was imported.'**
  String get settingsDataImportNotABackup;

  /// The backup's version field is missing or not a whole number (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This backup has no version number, so it can\'t be read safely. Nothing was imported.'**
  String get settingsDataImportNoVersion;

  /// The backup's version is newer than this app understands (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This backup was made by a newer version of Zodiann. Update the app and try again. Nothing was imported.'**
  String get settingsDataImportNewerVersion;

  /// A setting or square in the backup is malformed (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This backup is damaged or incomplete. Nothing was imported.'**
  String get settingsDataImportInvalid;

  /// The file is larger than the size limit (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This file is too large to be a backup (the limit is {mb} MB). Nothing was imported.'**
  String settingsDataImportTooLarge(int mb);

  /// The backup holds more squares than the cap, so it could never fit (DATA-2; ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'This backup holds more than the {max} squares Zodiann can keep. Nothing was imported.'**
  String settingsDataImportTooManySquares(int max);

  /// Title of the message shown when the backup's squares would pass the saved-squares cap (DATA-2; ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Not enough room'**
  String get settingsDataImportCapTitle;

  /// Body of the cap message: the backup's squares plus the stored ones would pass the cap (DATA-2; ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'The backup has {inFile, plural, =1{1 square} other{{inFile} squares}} and you already have {stored} saved. That would pass the limit of {max}. Nothing was imported. Delete some saved squares and try again.'**
  String settingsDataImportCapMessage(int inFile, int stored, int max);

  /// The store became full between checking the file and importing it (DATA-2; ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Your saved squares filled up before the import finished. Nothing was imported. Delete some saved squares and try again.'**
  String get settingsDataImportFullMessage;

  /// Title of the message shown when the squares were added but the settings could not be replaced (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Import incomplete'**
  String get settingsDataImportPartialTitle;

  /// Body of the incomplete-import message (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'The squares were added, but your settings could not be replaced.'**
  String get settingsDataImportPartialMessage;

  /// Title of the message shown when the import failed and nothing was imported (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get settingsDataImportFailedTitle;

  /// Body of the failed-import message (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Nothing was imported. Please try again.'**
  String get settingsDataImportFailedMessage;

  /// Title of the message shown when the backup could not be made (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Export failed'**
  String get settingsDataExportFailedTitle;

  /// Body of the failed-export message (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'The backup could not be made. Please try again.'**
  String get settingsDataExportFailedMessage;

  /// Title of the note shown after an export that left out squares that could not be read (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Some squares are missing'**
  String get settingsDataExportSkippedTitle;

  /// Body of the note about unreadable squares left out of the backup (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'{skipped, plural, =1{1 saved square could not be read and is} other{{skipped} saved squares could not be read and are}} not in the backup.'**
  String settingsDataExportSkippedMessage(int skipped);

  /// Button that closes the export and import messages (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get settingsDataResultOk;

  /// Title of the message shown when Delete all data is confirmed while an import is still running (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Another operation is running'**
  String get settingsDataDeleteBusyTitle;

  /// Message shown when Delete all data is confirmed while an import is still running; nothing was deleted (ZOD-DAT-008).
  ///
  /// In en, this message translates to:
  /// **'Nothing was deleted, because an import is still running. Wait for it to finish and try again.'**
  String get settingsDataDeleteBusyMessage;

  /// About hero: the app version (kit.js version). The app supplies the number (MAJOR.MINOR.PATCH, Western digits); the build number is never shown (ZOD-ABT-001).
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// About hero: the date the app was built (kit.js build). The date arrives already formatted YYYY.MM.DD in Western digits; it is the build date, not a build number (ZOD-ABT-001).
  ///
  /// In en, this message translates to:
  /// **'Build {date}'**
  String aboutBuildDate(String date);

  /// About hero: the one-sentence purpose (kit.js aboutLead), without a serial comma as in the reference screenshot (ZOD-ABT-001).
  ///
  /// In en, this message translates to:
  /// **'A precise instrument for time cycles: real planet positions on a zodiac wheel, and the Gann Square of Nine where every cell is a number, a day or a 4-hour block.'**
  String get aboutPurpose;

  /// About: title of the Privacy block (kit.js privacy; ZOD-ABT-006).
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get aboutPrivacyTitle;

  /// About: the Privacy block's fixed sentence (kit.js privacyText; DATA-5 to DATA-8). Plain text, no emphasis or link, as the reference (ZOD-ABT-006).
  ///
  /// In en, this message translates to:
  /// **'No account, no network access, no analytics. Settings and saved squares stay on this device.'**
  String get aboutPrivacyText;

  /// About: title of the Not advice notice (kit.js disclaimer; R-5; ZOD-ABT-005).
  ///
  /// In en, this message translates to:
  /// **'Not advice'**
  String get aboutNotAdviceTitle;

  /// About: the Not advice notice's fixed sentence (kit.js disclaimerText; R-5). The Excel Details sheet carries the same sentence (ZOD-XLS-006, ZOD-ABT-005).
  ///
  /// In en, this message translates to:
  /// **'Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell.'**
  String get aboutNotAdviceText;

  /// About: title of the Computation sources panel (kit.js sources; Appendix F; ZOD-ABT-002).
  ///
  /// In en, this message translates to:
  /// **'Computation sources'**
  String get aboutSourcesTitle;

  /// About: Computation sources column header (about.html; ZOD-ABT-002).
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get aboutSourcesColSource;

  /// About: Computation sources column header (kit.js role; ZOD-ABT-002).
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get aboutSourcesColRole;

  /// About: Computation sources column header (kit.js accuracy; ZOD-ABT-002).
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get aboutSourcesColAccuracy;

  /// About sources row 1, source (about.html src; Appendix F; product name).
  ///
  /// In en, this message translates to:
  /// **'Swiss Ephemeris, JPL data files'**
  String get aboutSourceSwissName;

  /// About sources row 1, role (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'Primary source'**
  String get aboutSourceSwissRole;

  /// About sources row 1, accuracy (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'Sub-arcsecond'**
  String get aboutSourceSwissAccuracy;

  /// About sources row 2, source (about.html src; Appendix F; product name).
  ///
  /// In en, this message translates to:
  /// **'Swiss Ephemeris, Moshier'**
  String get aboutSourceMoshierName;

  /// About sources row 2, role (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'When the files are missing, with a message'**
  String get aboutSourceMoshierRole;

  /// About sources row 2, accuracy (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'Lower than the files'**
  String get aboutSourceMoshierAccuracy;

  /// About sources row 3, source (about.html src; Appendix F; product name).
  ///
  /// In en, this message translates to:
  /// **'astronomy-engine'**
  String get aboutSourceEngineName;

  /// About sources row 3, role (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'Backup and test comparison'**
  String get aboutSourceEngineRole;

  /// About sources row 3, accuracy (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'An arcminute or better'**
  String get aboutSourceEngineAccuracy;

  /// About sources row 4, source (about.html src; Appendix F; product name).
  ///
  /// In en, this message translates to:
  /// **'JPL Horizons'**
  String get aboutSourceHorizonsName;

  /// About sources row 4, role (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'Reference data for tests only'**
  String get aboutSourceHorizonsRole;

  /// About sources row 4, accuracy (about.html src; Appendix F).
  ///
  /// In en, this message translates to:
  /// **'The reference'**
  String get aboutSourceHorizonsAccuracy;

  /// About: title of the Method settings panel (kit.js method; ZOD-ABT-003).
  ///
  /// In en, this message translates to:
  /// **'Method settings'**
  String get aboutMethodTitle;

  /// About: Method settings column header (kit.js param; ZOD-ABT-003).
  ///
  /// In en, this message translates to:
  /// **'Parameter'**
  String get aboutMethodColParameter;

  /// About: Method settings column header (kit.js value; ZOD-ABT-003).
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get aboutMethodColValue;

  /// About method row 1, parameter (about.html meth; specification: Computation settings that must be fixed and documented).
  ///
  /// In en, this message translates to:
  /// **'Viewpoint'**
  String get aboutMethodViewpointName;

  /// About method row 1, value.
  ///
  /// In en, this message translates to:
  /// **'Geocentric'**
  String get aboutMethodViewpointValue;

  /// About method row 2, parameter.
  ///
  /// In en, this message translates to:
  /// **'Position type'**
  String get aboutMethodPositionTypeName;

  /// About method row 2, value.
  ///
  /// In en, this message translates to:
  /// **'Apparent: light time, aberration, light deflection and nutation'**
  String get aboutMethodPositionTypeValue;

  /// About method row 3, parameter.
  ///
  /// In en, this message translates to:
  /// **'Reference frame'**
  String get aboutMethodReferenceFrameName;

  /// About method row 3, value.
  ///
  /// In en, this message translates to:
  /// **'Ecliptic and equinox of date (tropical), no extra precession correction'**
  String get aboutMethodReferenceFrameValue;

  /// About method row 4, parameter (the specification calls it Ascending node).
  ///
  /// In en, this message translates to:
  /// **'Lunar node'**
  String get aboutMethodLunarNodeName;

  /// About method row 4, value: the mean node, the only node the app computes until ZOD-SET-006 adds the true-node setting.
  ///
  /// In en, this message translates to:
  /// **'Mean'**
  String get aboutMethodLunarNodeValue;

  /// About method row 5, parameter.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get aboutMethodTimeName;

  /// About method row 5, value.
  ///
  /// In en, this message translates to:
  /// **'Local time converted to UTC, then to terrestrial time (ΔT)'**
  String get aboutMethodTimeValue;

  /// About method row 6, parameter.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get aboutMethodDateRangeName;

  /// About method row 6, value. The specification's phrasing, with no year (D22): the range lives in SupportedDateRange only.
  ///
  /// In en, this message translates to:
  /// **'The coverage of the packaged data files. Outside it, a message replaces the result'**
  String get aboutMethodDateRangeValue;

  /// About method row 7, parameter.
  ///
  /// In en, this message translates to:
  /// **'Retrograde'**
  String get aboutMethodRetrogradeName;

  /// About method row 7, value.
  ///
  /// In en, this message translates to:
  /// **'By the sign of the speed from the ephemeris'**
  String get aboutMethodRetrogradeValue;

  /// About screen: the Gann method panel title (about.html gannMethod; ZOD-ABT-004).
  ///
  /// In en, this message translates to:
  /// **'Gann method'**
  String get aboutGannTitle;

  /// About screen: the sentence above the formula block (about.html; ZOD-ABT-004). The formula block itself is not translated.
  ///
  /// In en, this message translates to:
  /// **'1 sits in the center, 2 to its left, and the spiral continues clockwise. The angle is measured from the axis of cell 2.'**
  String get aboutGannText;

  /// About screen: the Open-source licenses panel title (kit.js licenses; ZOD-ABT-007).
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutLicensesTitle;

  /// About screen: the attribution sentence under the licence tags (ZOD-ABT-007, ZOD-FND-010 and ZOD-FND-015 notes). Plain text, not a link; it names no AGPL version, does not promote the vendor and makes no claim about release tags (none exist yet; ZOD-REL-003).
  ///
  /// In en, this message translates to:
  /// **'Swiss Ephemeris is used under the GNU Affero General Public License. The source code of this app is published at github.com/yoadazani/zodiann.'**
  String get aboutLicensesSwissNote;

  /// Degree-crossings panel head: the Export button (MASTER 7.3; ZOD-XLS-013).
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get crossingsExport;

  /// Screen-reader label of the degree-crossings Export button (ZOD-XLS-013).
  ///
  /// In en, this message translates to:
  /// **'Export the degree crossings'**
  String get crossingsExportSemantics;

  /// Degree-crossings Export menu item: an .xlsx file (ZOD-XLS-013).
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get crossingsExportXlsx;

  /// Name of the worksheet in the degree-crossings Excel file (ZOD-XLS-013). At most 31 characters and none of [ ] : * ? / \.
  ///
  /// In en, this message translates to:
  /// **'Degree crossings'**
  String get crossingsExportSheetName;

  /// Name of the Square worksheet in the Excel export (L-15; ZOD-XLS-016). 1 to 31 characters, none of [ ] : * ? / \; different from the other sheet names.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get xlsSheetSquare;

  /// Name of the Cell list worksheet in the Excel export (L-15; ZOD-XLS-016). Same limits as the Square sheet name.
  ///
  /// In en, this message translates to:
  /// **'Cell list'**
  String get xlsSheetCellList;

  /// Name of the Details worksheet in the Excel export (L-15; ZOD-XLS-016). Same limits as the Square sheet name.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get xlsSheetDetails;

  /// Cell list column header: the cell number (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get xlsHeaderNumber;

  /// Cell list column header: the number multiplied by itself (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get xlsHeaderSquare;

  /// Cell list column header: the cell date (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get xlsHeaderDate;

  /// Cell list column header: the day of the week (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get xlsHeaderWeekday;

  /// Cell list column header: the time of day (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get xlsHeaderTime;

  /// Cell list column header: axis, diagonal or eighth (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get xlsHeaderHighlight;

  /// Cell list column header: the cell position in the Square sheet (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get xlsHeaderPosition;

  /// Weekday name in the Cell list file, Sunday first (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get xlsWeekdaySunday;

  /// Weekday name in the Cell list file (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get xlsWeekdayMonday;

  /// Weekday name in the Cell list file (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get xlsWeekdayTuesday;

  /// Weekday name in the Cell list file (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get xlsWeekdayWednesday;

  /// Weekday name in the Cell list file (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get xlsWeekdayThursday;

  /// Weekday name in the Cell list file (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get xlsWeekdayFriday;

  /// Weekday name in the Cell list file (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get xlsWeekdaySaturday;

  /// Label of the step-in-hours cell on the Square and Details sheets (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Step (hours)'**
  String get xlsStepHoursLabel;

  /// Hint above the Square sheet (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Change the amber center cell to move the square.'**
  String get xlsSquareHint;

  /// Input message of the Anchor cell (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Change here'**
  String get xlsAnchorPrompt;

  /// Title of the validation error messages in the Excel file; at most 32 characters (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Not allowed'**
  String get xlsErrorTitle;

  /// Validation error of the Anchor cell in numbers mode; at most 255 characters (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Enter a number.'**
  String get xlsNumberError;

  /// Validation error of the Anchor cell in dates mode (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date.'**
  String get xlsDateError;

  /// Validation error of the Anchor cell in date and time mode (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date and time.'**
  String get xlsDateTimeError;

  /// Validation error of the step cell (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number of hours from 1 to 24.'**
  String get xlsStepHoursError;

  /// Details sheet label (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Today\'s cell'**
  String get xlsDetailsTodayCell;

  /// Details sheet label; {square} is the translated name of the Square sheet (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Today\'s position in the {square} sheet'**
  String xlsDetailsTodayPosition(String square);

  /// Details sheet label (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Spiral direction'**
  String get xlsDetailsSpiralLabel;

  /// Details sheet label (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'How the angle is measured'**
  String get xlsDetailsAngleRuleLabel;

  /// Details sheet label of the creation date (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get xlsDetailsCreated;

  /// Details sheet label (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Reading note'**
  String get xlsDetailsReadingNoteLabel;

  /// Details sheet: shown when today is outside the square (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Not in this square'**
  String get xlsDetailsTodayNotInSquare;

  /// Details sheet: shown in numbers mode (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Numbers mode has no today'**
  String get xlsDetailsTodayNotApplicable;

  /// Details sheet: the spiral direction sentence (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Starts west of the center and runs clockwise.'**
  String get xlsDetailsSpiral;

  /// Details sheet: how to read the colors, rings and angles (ZOD-XLS-016).
  ///
  /// In en, this message translates to:
  /// **'Fill colors, rings and angles belong to a cell\'s position, not to its value. Changing the Anchor changes the values, the dates and today\'s mark, not the geometry.'**
  String get xlsDetailsReadingNote;

  /// Details sheet label of the re-export limit (ZOD-XLS-017).
  ///
  /// In en, this message translates to:
  /// **'Changing size or mode'**
  String get xlsDetailsLimitReExportLabel;

  /// Details sheet: the file's size and mode are fixed; changing them needs a new export (ZOD-XLS-017).
  ///
  /// In en, this message translates to:
  /// **'The size and the mode can\'t be changed inside this file. Export again from the app to change them.'**
  String get xlsDetailsLimitReExport;

  /// Details sheet label of the no-time-zone limit, date-and-time mode only (ZOD-XLS-017).
  ///
  /// In en, this message translates to:
  /// **'No time zone'**
  String get xlsDetailsLimitNoTimeZoneLabel;

  /// Details sheet: the file has no time zone, so a daylight-saving jump is not modeled (ZOD-XLS-017).
  ///
  /// In en, this message translates to:
  /// **'This file has no time zone. On days when the clock jumps for daylight saving, a cell may show a different hour than the app.'**
  String get xlsDetailsLimitNoTimeZone;

  /// Export error toast, the anchor date is before 1900, which Excel cannot hold: cause and remedy (EX-6; ZOD-XLS-017).
  ///
  /// In en, this message translates to:
  /// **'Export failed: dates before 1900 can\'t be exported. Choose a later anchor date and try again.'**
  String get exportErrorAnchorBefore1900;
}

class _ZodiannLocalizationsDelegate
    extends LocalizationsDelegate<ZodiannLocalizations> {
  const _ZodiannLocalizationsDelegate();

  @override
  Future<ZodiannLocalizations> load(Locale locale) {
    return SynchronousFuture<ZodiannLocalizations>(
      lookupZodiannLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'he'].contains(locale.languageCode);

  @override
  bool shouldReload(_ZodiannLocalizationsDelegate old) => false;
}

ZodiannLocalizations lookupZodiannLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return ZodiannLocalizationsEn();
    case 'he':
      return ZodiannLocalizationsHe();
  }

  throw FlutterError(
    'ZodiannLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
