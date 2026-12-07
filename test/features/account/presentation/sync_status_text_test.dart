import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/features/account/data/auto_sync_coordinator.dart';
import 'package:spendings/features/account/presentation/sync_status_text.dart';
import 'package:spendings/l10n/app_localizations.dart';

final _now = DateTime.utc(2026, 12, 8, 12);

void main() {
  /// Texte de [status] dans la langue [locale], avec la dernière synchro il y
  /// a [ago] (`null` = jamais).
  Future<String> textOf(
    WidgetTester tester,
    SyncStatus status, {
    Duration? ago,
    String locale = 'fr',
  }) async {
    late String text;
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            text = syncStatusText(
              context,
              status,
              savedAt: ago == null ? null : _now.subtract(ago),
              now: _now,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return text;
  }

  group('synced : texte relatif', () {
    final cases = <(Duration, String, String)>[
      (Duration.zero, "Synchronisé à l'instant", 'Synced just now'),
      (
        const Duration(seconds: 59),
        "Synchronisé à l'instant",
        'Synced just now',
      ),
      (
        const Duration(minutes: 1),
        'Synchronisé il y a 1 min',
        'Synced 1 min ago',
      ),
      (
        const Duration(minutes: 59, seconds: 59),
        'Synchronisé il y a 59 min',
        'Synced 59 min ago',
      ),
      (const Duration(hours: 1), 'Synchronisé il y a 1 h', 'Synced 1 h ago'),
      (
        const Duration(hours: 23, minutes: 59),
        'Synchronisé il y a 23 h',
        'Synced 23 h ago',
      ),
    ];
    for (final (ago, fr, en) in cases) {
      testWidgets('il y a $ago', (tester) async {
        expect(await textOf(tester, SyncStatus.synced, ago: ago), fr);
        expect(
          await textOf(tester, SyncStatus.synced, ago: ago, locale: 'en'),
          en,
        );
      });
    }

    testWidgets('24 h ou plus : date et heure', (tester) async {
      final text = await textOf(
        tester,
        SyncStatus.synced,
        ago: const Duration(hours: 24),
      );
      expect(text, startsWith('Dernière synchronisation : '));
    });

    testWidgets('jamais synchronisé', (tester) async {
      expect(await textOf(tester, SyncStatus.synced), 'Jamais synchronisé');
    });
  });

  group('autres états', () {
    final cases = <(SyncStatus, String, String)>[
      (SyncStatus.syncing, 'Synchronisation en cours…', 'Syncing…'),
      (
        SyncStatus.offline,
        'Hors-ligne — reprise au retour du réseau',
        'Offline — resumes when the network is back',
      ),
      (
        SyncStatus.retrying,
        'Problème temporaire — nouvel essai automatique',
        'Temporary problem — retrying automatically',
      ),
      (
        SyncStatus.accessNeeded,
        'Accès à Google Drive à renouveler',
        'Google Drive access needs renewing',
      ),
      (
        SyncStatus.fileProblem,
        "Fichier Drive illisible ou d'une version plus récente",
        'Drive file unreadable or from a newer version',
      ),
    ];
    for (final (status, fr, en) in cases) {
      testWidgets(status.name, (tester) async {
        expect(
          await textOf(tester, status, ago: const Duration(minutes: 3)),
          fr,
        );
        expect(
          await textOf(
            tester,
            status,
            ago: const Duration(minutes: 3),
            locale: 'en',
          ),
          en,
        );
      });
    }
  });

  test('action requise : seulement accès et fichier', () {
    expect(
      {
        for (final s in SyncStatus.values)
          if (syncStatusNeedsAction(s)) s,
      },
      {SyncStatus.accessNeeded, SyncStatus.fileProblem},
    );
  });
}
