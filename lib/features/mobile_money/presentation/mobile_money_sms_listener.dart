import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/mobile_money_sms_providers.dart';
import '../data/mobile_money_sms_sync.dart';
import '../data/native_sms_channel.dart';
import '../domain/mobile_money_sms_state.dart';

/// Branche la réception des SMS sur toute l'application (D5, D6, D9 de
/// l'étape 4.7). Sans effet hors Android.
///
/// Déclencheurs : l'état de 4.6 au démarrage et à chaque changement
/// (aligne le récepteur, traite la file), le retour au premier plan, et
/// chaque SMS mis en file pendant que l'app tourne.
class MobileMoneySmsListener extends ConsumerStatefulWidget {
  const MobileMoneySmsListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<MobileMoneySmsListener> createState() =>
      _MobileMoneySmsListenerState();
}

class _MobileMoneySmsListenerState
    extends ConsumerState<MobileMoneySmsListener> {
  AppLifecycleListener? _lifecycle;
  StreamSubscription<void>? _queued;
  MobileMoneySmsState? _applied;

  @override
  void initState() {
    super.initState();
    if (!ref.read(mobileMoneySmsAvailableProvider)) return;
    final sync = ref.read(mobileMoneySmsSyncProvider);
    ref.listenManual<AsyncValue<MobileMoneySmsState>>(
      mobileMoneySmsStateProvider,
      (_, next) {
        final state = next.value;
        // Pendant un rechargement, la valeur précédente est conservée :
        // n'appliquer qu'un vrai changement.
        if (state == null || state == _applied) return;
        _applied = state;
        unawaited(sync.applyState(state));
      },
      fireImmediately: true,
    );
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(sync.drain()));
    _queued = ref
        .read(nativeSmsChannelProvider)
        .queued
        .listen((_) => unawaited(sync.drain()), onError: (Object _) {});
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    unawaited(_queued?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
