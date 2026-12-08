import 'dart:async';

import 'package:drift/drift.dart' show TableUpdate, TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../../data/database/database_providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../debts/data/debt_repository.dart';
import '../data/reminder_providers.dart';
import '../data/reminder_scheduler.dart';

/// Hôte des rappels d'échéance (étape 7.2, D2, D6), placé à la racine de
/// l'app : recalcule les rappels au démarrage, au retour au premier plan, à
/// chaque modification des dettes, remboursements ou personnes (y compris
/// après une fusion de synchro) et au changement de langue.
///
/// Sur une plateforme sans notifications programmables, il ne fait rien.
/// N'affiche rien : il enveloppe seulement [child].
class DueRemindersHost extends ConsumerStatefulWidget {
  const DueRemindersHost({
    required this.child,
    this.debounce = const Duration(seconds: 1),
    super.key,
  });

  final Widget child;

  /// Attente après une modification, pour regrouper les rafales (fusion).
  final Duration debounce;

  @override
  ConsumerState<DueRemindersHost> createState() => _DueRemindersHostState();
}

class _DueRemindersHostState extends ConsumerState<DueRemindersHost>
    with WidgetsBindingObserver {
  StreamSubscription<Set<TableUpdate>>? _tables;
  StreamSubscription<String>? _taps;
  Timer? _timer;
  Locale? _locale;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!ref.read(dueRemindersSupportedProvider)) return;
    final db = ref.read(appDatabaseProvider);
    _tables = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([db.people, db.debts, db.repayments]),
        )
        .listen((_) => _later());
    // Notification touchée : app ouverte, ou lancée à froid (D4).
    final scheduler = ref.read(reminderSchedulerProvider);
    _taps = scheduler.taps.listen(_open);
    unawaited(_openLaunch(scheduler));
  }

  Future<void> _openLaunch(ReminderScheduler scheduler) async {
    try {
      final payload = await scheduler.takeLaunchPayload();
      if (payload != null) await _open(payload);
    } on Object {
      // Silencieux (D7).
    }
  }

  /// Ouvre le détail de la dette ; si elle n'existe plus, l'onglet Dettes.
  Future<void> _open(String debtId) async {
    try {
      final found = await ref.read(debtRepositoryProvider).findById(debtId);
      if (!mounted) return;
      ref
          .read(routerProvider)
          .go(found == null ? AppRoutes.debts : AppRoutes.debtDetail(debtId));
    } on Object {
      // Silencieux (D7).
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Au démarrage et quand la langue change : les textes des rappels
    // dépendent d'elle.
    final locale = Localizations.maybeLocaleOf(context);
    if (locale != _locale) {
      _locale = locale;
      _now();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_tables?.cancel());
    unawaited(_taps?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _now();
  }

  void _later() {
    _timer?.cancel();
    _timer = Timer(widget.debounce, () {
      _timer = null;
      _now();
    });
  }

  void _now() {
    if (!ref.read(dueRemindersSupportedProvider)) return;
    final l10n = AppLocalizations.of(context);
    unawaited(_run(l10n));
  }

  Future<void> _run(AppLocalizations l10n) async {
    try {
      await ref.read(dueReminderServiceProvider).resync(l10n);
    } on Object {
      // Silencieux (D7) : le prochain événement réessaiera.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
