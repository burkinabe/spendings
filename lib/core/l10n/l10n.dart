import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

export '../../l10n/app_localizations.dart';

/// Accès court aux textes traduits : `context.l10n.navDashboard`.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
