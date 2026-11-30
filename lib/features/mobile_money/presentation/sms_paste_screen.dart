import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/l10n/l10n.dart';
import '../data/sms_import_repository.dart';
import '../domain/parsed_mobile_money_sms.dart';

/// Expéditeur reconnu par le point d'entrée, pour chaque opérateur.
const pasteSenders = {
  MobileMoneyOperator.orangeMoney: 'OrangeMoney',
  MobileMoneyOperator.moovMoney: 'Moov Money',
};

/// Importe le texte d'un SMS collé (D9 de la phase 4.5).
///
/// Se ferme avec `true` quand une proposition est ajoutée ; reste ouvert et
/// explique pourquoi sinon (déjà connu, non reconnu).
class SmsPasteScreen extends ConsumerStatefulWidget {
  const SmsPasteScreen({super.key});

  @override
  ConsumerState<SmsPasteScreen> createState() => _SmsPasteScreenState();
}

class _SmsPasteScreenState extends ConsumerState<SmsPasteScreen> {
  final _text = TextEditingController();
  MobileMoneyOperator _operator = MobileMoneyOperator.orangeMoney;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.smsPasteTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l10n.smsPasteOperator,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            SegmentedButton<MobileMoneyOperator>(
              segments: [
                for (final operator in pasteSenders.keys)
                  ButtonSegment(
                    value: operator,
                    label: Text(l10n.smsOperator(operator.name)),
                  ),
              ],
              selected: {_operator},
              onSelectionChanged: (selection) => setState(() {
                _operator = selection.single;
                _error = null;
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('smsPasteField'),
              controller: _text,
              minLines: 5,
              maxLines: 12,
              maxLength: SmsImportRepository.maxBodyLength,
              decoration: InputDecoration(
                labelText: l10n.smsPasteLabel,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
                errorText: _error,
                errorMaxLines: 3,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste),
                  label: Text(l10n.smsPasteFromClipboard),
                ),
                FilledButton(
                  onPressed: _saving ? null : _add,
                  child: Text(l10n.smsPasteAdd),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    setState(() {
      _text.text = text.length > SmsImportRepository.maxBodyLength
          ? text.substring(0, SmsImportRepository.maxBodyLength)
          : text;
      _error = null;
    });
  }

  Future<void> _add() async {
    final l10n = context.l10n;
    final body = _text.text.trim();
    if (body.isEmpty) {
      setState(() => _error = l10n.smsPasteRequired);
      return;
    }
    setState(() => _saving = true);
    final result = await ref
        .read(smsImportRepositoryProvider)
        .importSms(
          sender: pasteSenders[_operator]!,
          body: body,
          receivedAt: ref.read(clockProvider)().toUtc(),
        );
    if (!mounted) return;
    switch (result) {
      case SmsImportResult.imported:
        Navigator.of(context).pop(true);
      case SmsImportResult.duplicate:
        setState(() {
          _saving = false;
          _error = l10n.smsPasteDuplicate;
        });
      case SmsImportResult.unrecognised:
        setState(() {
          _saving = false;
          _error = l10n.smsPasteUnrecognised(l10n.smsOperator(_operator.name));
        });
    }
  }
}
