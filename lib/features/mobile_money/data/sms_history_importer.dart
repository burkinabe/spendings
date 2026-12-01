import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/mobile_money_sms_state.dart';
import '../domain/sms_import_period.dart';
import 'native_sms_channel.dart';
import 'sms_import_repository.dart';

/// Avancement ou résultat d'un import d'anciens SMS (D5, D6 de
/// l'étape 4.8).
@immutable
class SmsHistoryImportProgress {
  const SmsHistoryImportProgress({
    this.scanned = 0,
    this.imported = 0,
    this.duplicates = 0,
    this.unrecognised = 0,
  });

  /// SMS parcourus dans la boîte de réception (tous expéditeurs).
  final int scanned;

  /// Propositions ajoutées à « À valider ».
  final int imported;

  /// Opérations déjà connues (en attente, validées ou ignorées).
  final int duplicates;

  /// SMS Mobile Money non reconnus (rien n'est stocké).
  final int unrecognised;

  /// SMS Mobile Money trouvés.
  int get found => imported + duplicates + unrecognised;

  SmsHistoryImportProgress _with({int scanned = 0, SmsImportResult? result}) =>
      SmsHistoryImportProgress(
        scanned: this.scanned + scanned,
        imported: imported + (result == SmsImportResult.imported ? 1 : 0),
        duplicates: duplicates + (result == SmsImportResult.duplicate ? 1 : 0),
        unrecognised:
            unrecognised + (result == SmsImportResult.unrecognised ? 1 : 0),
      );

  @override
  bool operator ==(Object other) =>
      other is SmsHistoryImportProgress &&
      other.scanned == scanned &&
      other.imported == imported &&
      other.duplicates == duplicates &&
      other.unrecognised == unrecognised;

  @override
  int get hashCode => Object.hash(scanned, imported, duplicates, unrecognised);

  @override
  String toString() =>
      'SmsHistoryImportProgress(scanned: $scanned, imported: $imported, '
      'duplicates: $duplicates, unrecognised: $unrecognised)';
}

/// Fin d'un import : comptes, et s'il a été annulé.
@immutable
class SmsHistoryImportResult {
  const SmsHistoryImportResult(this.counts, {this.cancelled = false});

  final SmsHistoryImportProgress counts;
  final bool cancelled;
}

/// Lecture de la boîte de réception impossible (permission retirée, erreur
/// Android) ; [partial] compte ce qui a été importé avant l'erreur, qui
/// reste. Ne contient jamais de texte de SMS.
class SmsHistoryReadException implements Exception {
  const SmsHistoryReadException(this.partial, {this.permissionDenied = false});

  final SmsHistoryImportProgress partial;
  final bool permissionDenied;

  @override
  String toString() =>
      'SmsHistoryReadException(permissionDenied: $permissionDenied)';
}

/// Demande d'arrêt d'un import, prise en compte entre deux SMS.
class SmsHistoryImportCancel {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;
}

/// Importe les anciens SMS Mobile Money d'une période (D5, D7 de
/// l'étape 4.8) : page après page, chaque SMS passe par `importSms`
/// (analyse et dédoublonnage de 4.4). Un seul import à la fois.
class SmsHistoryImporter {
  SmsHistoryImporter(this._channel, this._imports);

  final NativeSmsChannel _channel;
  final SmsImportRepository _imports;

  bool _running = false;

  bool get running => _running;

  /// Lance l'import de [period]. Refusé (`StateError`) si [state] n'est pas
  /// `enabled` ou si un import est déjà en cours. Lève
  /// [SmsHistoryReadException] si la boîte ne peut pas être lue ; ce qui a
  /// été importé avant reste.
  Future<SmsHistoryImportResult> run(
    SmsImportPeriod period, {
    required MobileMoneySmsState state,
    SmsHistoryImportCancel? cancel,
    void Function(SmsHistoryImportProgress progress)? onProgress,
  }) async {
    if (!state.canReadSms) {
      throw StateError('Lecture des SMS non activée');
    }
    if (_running) throw StateError('Import déjà en cours');
    _running = true;
    var counts = const SmsHistoryImportProgress();
    try {
      InboxCursor? after;
      do {
        if (cancel?.isCancelled ?? false) {
          return SmsHistoryImportResult(counts, cancelled: true);
        }
        final InboxPage page;
        try {
          page = await _channel.readInbox(
            from: period.start,
            to: period.end,
            after: after,
          );
        } on PlatformException catch (e) {
          throw SmsHistoryReadException(
            counts,
            permissionDenied: e.code == 'permission_denied',
          );
        } on Object {
          throw SmsHistoryReadException(counts);
        }
        counts = counts._with(scanned: page.scanned - page.messages.length);
        for (final sms in page.messages) {
          if (cancel?.isCancelled ?? false) {
            return SmsHistoryImportResult(counts, cancelled: true);
          }
          final result = await _imports.importSms(
            sender: sms.sender,
            body: sms.body,
            receivedAt: sms.receivedAt,
          );
          counts = counts._with(scanned: 1, result: result);
          onProgress?.call(counts);
        }
        onProgress?.call(counts);
        after = page.next;
      } while (after != null);
      return SmsHistoryImportResult(counts);
    } finally {
      _running = false;
    }
  }
}

final smsHistoryImporterProvider = Provider<SmsHistoryImporter>(
  (ref) => SmsHistoryImporter(
    ref.watch(nativeSmsChannelProvider),
    ref.watch(smsImportRepositoryProvider),
  ),
);
