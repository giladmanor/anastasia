import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../profiles/profile.dart';

/// Gets a gendered string from the ARB files.
typedef GenderedString = String Function(AppLocalizations l10n, String gender);

/// Shows a text for the child in the form for the gender of the current profile.
///
/// Example: `ChildText((l10n, gender) => l10n.tryAgain(gender))`.
class ChildText extends StatelessWidget {
  const ChildText(this.text, {super.key, this.style, this.textAlign});

  final GenderedString text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Returns the string for the gender of the current profile.
  static String resolve(BuildContext context, GenderedString text) {
    final gender = ProfileScope.of(context).gender;
    return text(AppLocalizations.of(context), gender.icuValue);
  }

  @override
  Widget build(BuildContext context) {
    return Text(resolve(context, text), style: style, textAlign: textAlign);
  }
}
