import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The localizations of the app: ours, then the framework's for the widgets.
///
/// Not the generated `ZodiannLocalizations.localizationsDelegates`: it lists
/// flutter_localizations' deprecated delegates, which register a different
/// `MaterialLocalizations` type than material_ui's widgets read. The app and
/// the image export (ZOD-XLS-015) both use this list.
final List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  ZodiannLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
