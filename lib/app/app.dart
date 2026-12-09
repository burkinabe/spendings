import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/account/presentation/auto_sync_host.dart';
import '../features/app_lock/presentation/app_lock_gate.dart';
import '../features/mobile_money/presentation/mobile_money_sms_listener.dart';
import '../features/reminders/presentation/due_reminders_host.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'theme.dart';

/// Langue utilisée quand celle de l'appareil n'est pas prise en charge.
const fallbackLocale = Locale('fr');

/// Racine de l'application. Doit être placée sous un [ProviderScope].
class SpendingsApp extends ConsumerWidget {
  const SpendingsApp({super.key, this.locale});

  /// Force une langue (tests, réglage futur) ; sinon celle de l'appareil.
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: locale,
      // Les délégués Material/Cupertino/Widgets viennent de material_ui :
      // ceux de flutter_localizations visent l'ancien package:flutter/material.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: resolveLocale,
      routerConfig: ref.watch(routerProvider),
      // Réception des SMS Mobile Money, active sur toute l'app (étape 4.7).
      // Synchro automatique avec Drive, active seulement après une première
      // synchro manuelle (étape 6.7).
      // Rappels d'échéance programmés par le système (étape 7.2).
      // Verrouillage de l'app, à l'intérieur des hôtes pour qu'ils restent actifs (étape 7.5).
      builder: (context, child) => AutoSyncHost(
        child: DueRemindersHost(
          child: MobileMoneySmsListener(
            child: AppLockGate(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}

/// Choisit la langue de l'appareil si elle est prise en charge, sinon le français.
Locale resolveLocale(Locale? deviceLocale, Iterable<Locale> supported) {
  for (final candidate in supported) {
    if (candidate.languageCode == deviceLocale?.languageCode) {
      return candidate;
    }
  }
  return fallbackLocale;
}
