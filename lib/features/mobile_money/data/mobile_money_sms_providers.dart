import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/data/settings_repository.dart';
import '../domain/mobile_money_sms_state.dart';
import 'sms_permission_service.dart';

/// Lecture des SMS possible sur cette plateforme : Android seulement (D8 de
/// la phase 4.6). Surchargé dans les tests.
final mobileMoneySmsAvailableProvider = Provider<bool>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
);

/// Accès aux permissions SMS ; un faux le remplace dans les tests.
final smsPermissionServiceProvider = Provider<SmsPermissionService>(
  (ref) => const PermissionHandlerSmsPermissionService(),
);

/// Réglage « Mobile Money (SMS) », en direct.
final mobileMoneySmsEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchMobileMoneySmsEnabled(),
);

/// Permissions SMS accordées. Relu à chaque retour au premier plan, car
/// l'utilisateur peut les retirer depuis Android (D6) ; `invalidate` après
/// une demande.
final smsPermissionGrantedProvider = FutureProvider<bool>((ref) async {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  try {
    final status = await ref.watch(smsPermissionServiceProvider).status();
    return status == SmsPermissionStatus.granted;
  } on Object {
    // Lecture impossible (plugin absent, erreur Android) : on considère la
    // permission non accordée plutôt que de masquer la tuile et la carte.
    return false;
  }
});

/// État effectif de la lecture des SMS (D6, D9) : réglage activé **et**
/// permission accordée. La permission n'est lue que si le réglage est
/// activé.
final mobileMoneySmsStateProvider = FutureProvider<MobileMoneySmsState>((
  ref,
) async {
  final available = ref.watch(mobileMoneySmsAvailableProvider);
  if (!available) return MobileMoneySmsState.unavailable;
  final settingEnabled = await ref.watch(mobileMoneySmsEnabledProvider.future);
  final permissionGranted =
      settingEnabled && await ref.watch(smsPermissionGrantedProvider.future);
  return MobileMoneySmsState.resolve(
    available: available,
    settingEnabled: settingEnabled,
    permissionGranted: permissionGranted,
  );
});
