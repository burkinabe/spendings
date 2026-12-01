import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../data/mobile_money_sms_providers.dart';
import '../data/sms_history_importer.dart';
import '../domain/sms_import_period.dart';

/// Après une activation réussie (D3 de l'étape 4.8) : propose d'importer
/// les SMS des 30 derniers jours ; « Importer » ouvre l'écran d'import qui
/// démarre aussitôt.
Future<void> offerSmsHistoryImport(BuildContext context) async {
  final l10n = context.l10n;
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.smsHistoryOfferTitle),
      content: Text(l10n.smsHistoryOfferBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.mobileMoneySmsLater),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.smsHistoryStart),
        ),
      ],
    ),
  );
  if (accepted == true && context.mounted) {
    await context.push<void>(AppRoutes.smsHistoryImportNow);
  }
}

/// Import des anciens SMS d'une période choisie (D2, D5–D7 de l'étape 4.8).
class SmsHistoryImportScreen extends ConsumerStatefulWidget {
  const SmsHistoryImportScreen({this.startImmediately = false, super.key});

  /// Lance aussitôt l'import des 30 derniers jours (proposition D3).
  final bool startImmediately;

  @override
  ConsumerState<SmsHistoryImportScreen> createState() =>
      _SmsHistoryImportScreenState();
}

enum _Phase { choosing, running, done, failed }

class _SmsHistoryImportScreenState
    extends ConsumerState<SmsHistoryImportScreen> {
  SmsImportPreset? _preset = SmsImportPreset.last30Days;
  SmsImportPeriod? _custom;
  _Phase _phase = _Phase.choosing;
  SmsHistoryImportProgress _progress = const SmsHistoryImportProgress();
  bool _cancelled = false;
  bool _permissionDenied = false;
  SmsHistoryImportCancel? _cancel;

  @override
  void initState() {
    super.initState();
    if (widget.startImmediately) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_start());
      });
    }
  }

  @override
  void dispose() {
    // Quitter l'écran arrête l'import ; ce qui est importé reste.
    _cancel?.cancel();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();

  SmsImportPeriod get _period =>
      _custom ?? SmsImportPeriod.preset(_preset!, _now);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: _phase != _Phase.running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel?.cancel();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.smsHistoryTitle)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: switch (_phase) {
              _Phase.choosing => _choosing(context),
              _Phase.running => _running(context),
              _Phase.done || _Phase.failed => _finished(context),
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _choosing(BuildContext context) {
    final l10n = context.l10n;
    final enabled = ref.watch(mobileMoneySmsStateProvider).value?.canReadSms;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(l10n.smsHistoryIntro),
      ),
      const SizedBox(height: 8),
      RadioGroup<Object>(
        groupValue: _custom != null ? _CustomChoice.instance : _preset,
        onChanged: (value) {
          if (value is SmsImportPreset) {
            setState(() {
              _preset = value;
              _custom = null;
            });
          } else {
            unawaited(_pickDates());
          }
        },
        child: Column(
          children: [
            for (final preset in SmsImportPreset.values)
              RadioListTile<Object>(
                key: Key('smsHistory_${preset.name}'),
                value: preset,
                title: Text(_presetLabel(context, preset)),
              ),
            RadioListTile<Object>(
              key: const Key('smsHistory_custom'),
              value: _CustomChoice.instance,
              title: Text(l10n.smsHistoryCustom),
              subtitle: _custom == null
                  ? null
                  : Text(
                      l10n.smsHistoryCustomRange(
                        AppDateFormat.day(context, _custom!.start),
                        AppDateFormat.day(context, _custom!.lastDay),
                      ),
                    ),
            ),
          ],
        ),
      ),
      if (enabled == false)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            l10n.smsHistoryNotEnabled,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: FilledButton.icon(
          key: const Key('smsHistoryStart'),
          onPressed: enabled == true ? _start : null,
          icon: const Icon(Icons.history),
          label: Text(l10n.smsHistoryStart),
        ),
      ),
    ];
  }

  List<Widget> _running(BuildContext context) {
    final l10n = context.l10n;
    return [
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: LinearProgressIndicator(),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Semantics(
          liveRegion: true,
          child: Text(
            l10n.smsHistoryProgress(_progress.scanned, _progress.found),
            key: const Key('smsHistoryProgress'),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: OutlinedButton(
          onPressed: () => _cancel?.cancel(),
          child: Text(l10n.commonCancel),
        ),
      ),
    ];
  }

  List<Widget> _finished(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final failed = _phase == _Phase.failed;
    final lines = <String>[
      if (failed)
        _permissionDenied
            ? l10n.smsHistoryPermissionError
            : l10n.smsHistoryReadError,
      if (_cancelled) l10n.smsHistoryCancelled,
      _summary(context),
    ];
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, line) in lines.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    line,
                    key: i == lines.length - 1
                        ? const Key('smsHistorySummary')
                        : null,
                    style: failed && i == 0
                        ? theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.error,
                          )
                        : theme.textTheme.bodyLarge,
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.smsHistoryClose),
            ),
            if (_progress.imported > 0)
              FilledButton(
                key: const Key('smsHistoryView'),
                onPressed: () => context.go(AppRoutes.smsInbox),
                child: Text(l10n.smsHistoryView),
              ),
          ],
        ),
      ),
    ];
  }

  String _summary(BuildContext context) {
    final l10n = context.l10n;
    if (_progress.found == 0) return l10n.smsHistoryResultNone;
    return [
      if (_progress.imported > 0)
        l10n.smsHistoryResultImported(_progress.imported),
      if (_progress.duplicates > 0)
        l10n.smsHistoryResultDuplicates(_progress.duplicates),
      if (_progress.unrecognised > 0)
        l10n.smsHistoryResultUnrecognised(_progress.unrecognised),
    ].join(' · ');
  }

  static String _presetLabel(BuildContext context, SmsImportPreset preset) {
    final l10n = context.l10n;
    return switch (preset) {
      SmsImportPreset.last7Days => l10n.smsHistoryLast7Days,
      SmsImportPreset.last30Days => l10n.smsHistoryLast30Days,
      SmsImportPreset.last3Months => l10n.smsHistoryLast3Months,
    };
  }

  Future<void> _pickDates() async {
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final current = _custom ?? SmsImportPeriod.preset(_preset!, now);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: SmsImportPeriod.earliest(now),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: current.start,
        end: current.lastDay,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _custom = SmsImportPeriod.custom(picked.start, picked.end, now);
      _preset = null;
    });
  }

  Future<void> _start() async {
    final state = ref.read(mobileMoneySmsStateProvider).value;
    if (state == null || !state.canReadSms) return;
    final period = _period;
    final cancel = SmsHistoryImportCancel();
    setState(() {
      _cancel = cancel;
      _phase = _Phase.running;
      _progress = const SmsHistoryImportProgress();
      _cancelled = false;
      _permissionDenied = false;
    });
    try {
      final result = await ref
          .read(smsHistoryImporterProvider)
          .run(
            period,
            state: state,
            cancel: cancel,
            onProgress: (p) {
              if (mounted) setState(() => _progress = p);
            },
          );
      if (!mounted) return;
      setState(() {
        _progress = result.counts;
        _cancelled = result.cancelled;
        _phase = _Phase.done;
      });
    } on SmsHistoryReadException catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = e.partial;
        _permissionDenied = e.permissionDenied;
        _phase = _Phase.failed;
      });
    } on StateError {
      // Import déjà en cours ou lecture désactivée entre-temps.
      if (!mounted) return;
      setState(() => _phase = _Phase.failed);
    }
  }
}

/// Valeur du bouton radio « Choisir les dates… ».
final class _CustomChoice {
  const _CustomChoice._();

  static const instance = _CustomChoice._();
}
