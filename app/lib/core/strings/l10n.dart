import 'package:flutter/widgets.dart';
import 'package:learnflex/l10n/app_localizations.dart';

export 'package:learnflex/l10n/app_localizations.dart';

/// The language the interface is drawn in when nothing else has been chosen.
const defaultLanguage = 'en';

/// The languages the interface can be drawn in, matching the ARB files under
/// `lib/l10n/` and the `MaterialApp`'s supported locales.
const interfaceLanguages = ['en', 'ar'];

/// The interface's text for the language the app is drawn in.
///
/// The ARB files under `lib/l10n/` are the source of truth; `AppLocalizations`
/// is generated from them, and the language the app is drawn in is the
/// `MaterialApp`'s locale — the one the interface-language cubit chose.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
