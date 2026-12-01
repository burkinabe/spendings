import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/mobile_money_sms_state.dart';
import 'native_sms_channel.dart';
import 'sms_import_repository.dart';

/// Fait passer les SMS reçus par le récepteur natif dans « À valider »
/// (D5–D7 de l'étape 4.7).
///
/// - [applyState] aligne le récepteur sur l'état de 4.6 : actif seulement
///   si `enabled` ; sinon désactivé et file vidée.
/// - [drain] importe chaque SMS en file (`importSms`, qui dédoublonne) puis
///   l'acquitte ; un SMS dont l'import échoue reste en file. Un seul
///   traitement à la fois : un appel pendant un traitement en relance un à
///   la fin.
class MobileMoneySmsSync {
  MobileMoneySmsSync(this._channel, this._imports);

  final NativeSmsChannel _channel;
  final SmsImportRepository _imports;

  bool _enabled = false;
  Future<void>? _running;
  bool _again = false;

  /// Vrai quand l'état est `enabled` (dernier état appliqué).
  bool get enabled => _enabled;

  Future<void> applyState(MobileMoneySmsState state) async {
    switch (state) {
      case MobileMoneySmsState.unavailable:
        _enabled = false;
      case MobileMoneySmsState.enabled:
        _enabled = true;
        await _guard(() => _channel.setReceiverEnabled(true));
        await drain();
      case MobileMoneySmsState.disabled:
      case MobileMoneySmsState.permissionRevoked:
        _enabled = false;
        // Un traitement en cours s'arrête au prochain SMS ; on l'attend
        // avant de vider la file.
        await _running;
        await _guard(() async {
          await _channel.setReceiverEnabled(false);
          await _channel.clear();
        });
    }
  }

  /// Traite la file si la lecture est active ; sans effet sinon.
  Future<void> drain() {
    if (!_enabled) return Future.value();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    final run = _loop().whenComplete(() => _running = null);
    _running = run;
    return run;
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _guard(_drainOnce);
    } while (_again && _enabled);
  }

  Future<void> _drainOnce() async {
    final pending = await _channel.pending();
    if (pending.isEmpty) return;
    final done = <String>[];
    for (final sms in pending) {
      if (!_enabled) break;
      try {
        // imported, duplicate et unrecognised : traité dans tous les cas.
        await _imports.importSms(
          sender: sms.sender,
          body: sms.body,
          receivedAt: sms.receivedAt,
        );
        done.add(sms.id);
      } on Object catch (error, stack) {
        // Reste en file pour la prochaine fois (D5).
        _report(error, stack);
      }
    }
    if (done.isNotEmpty) await _channel.acknowledge(done);
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  /// Signale l'erreur sans jamais y joindre de texte de SMS.
  void _report(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'mobile_money',
        context: ErrorDescription('while processing received Mobile Money SMS'),
        silent: true,
      ),
    );
  }
}

final mobileMoneySmsSyncProvider = Provider<MobileMoneySmsSync>(
  (ref) => MobileMoneySmsSync(
    ref.watch(nativeSmsChannelProvider),
    ref.watch(smsImportRepositoryProvider),
  ),
);
