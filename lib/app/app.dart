import 'package:material_ui/material_ui.dart';

import '../core/profiles/profile.dart';
import '../l10n/app_localizations.dart';
import 'home_screen.dart';

/// The default UI language. Hebrew gives a right-to-left (RTL) layout.
const Locale defaultLocale = Locale('he');

/// The localization delegates of the app.
///
/// The Material, Cupertino, and widgets delegates come from `material_ui`.
/// The generated list `AppLocalizations.localizationsDelegates` uses
/// deprecated delegates, so the app does not use it.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// The root widget of the app.
class AnastasiaApp extends StatelessWidget {
  const AnastasiaApp({
    super.key,
    this.locale = defaultLocale,
    this.profile = ChildProfile.stub,
  });

  /// The UI language. Tests can set a different locale.
  final Locale locale;

  /// The current child profile. M1 uses a stub profile.
  final ChildProfile profile;

  @override
  Widget build(BuildContext context) {
    return ProfileScope(
      profile: profile,
      child: MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE91E63)),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
