import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_icons.dart';
import '../../transactions/presentation/amount_format.dart';
import '../data/mobile_money_sms_providers.dart';
import '../data/sms_import_repository.dart';
import '../domain/mobile_money_sms_state.dart';
import '../domain/parsed_mobile_money_sms.dart';
import '../domain/sms_import.dart';
import 'mobile_money_sms_entry.dart';

/// Propositions en attente, de la plus récente à la plus ancienne.
final pendingSmsImportsProvider = StreamProvider<List<SmsImport>>(
  (ref) => ref.watch(smsImportRepositoryProvider).watchPending(),
);

/// Nombre de propositions en attente (badge, D1 de la phase 4.5).
final pendingSmsCountProvider = StreamProvider<int>(
  (ref) => ref.watch(smsImportRepositoryProvider).watchPendingCount(),
);

/// Catégorie suggérée pour une proposition (D6 de la phase 4.5).
final _suggestedCategoryProvider = FutureProvider.autoDispose
    .family<Category?, SmsImport>(
      (ref, sms) => ref.watch(smsImportRepositoryProvider).suggestCategory(sms),
    );

/// Boîte « À valider » : opérations Mobile Money détectées, à valider ou
/// ignorer (phase 4.5).
class SmsInboxScreen extends ConsumerStatefulWidget {
  const SmsInboxScreen({super.key});

  @override
  ConsumerState<SmsInboxScreen> createState() => _SmsInboxScreenState();
}

class _SmsInboxScreenState extends ConsumerState<SmsInboxScreen> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// Catégorie choisie par l'utilisateur, par proposition.
  final _chosen = <String, Category>{};

  /// Propositions en cours de décision, masquées sans attendre le flux.
  final _busy = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pending = ref.watch(pendingSmsImportsProvider);
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.smsInboxTitle),
          actions: [
            // Import des anciens SMS, seulement si la lecture est active
            // (D1 de l'étape 4.8).
            if (ref.watch(mobileMoneySmsStateProvider).value ==
                MobileMoneySmsState.enabled)
              IconButton(
                key: const Key('smsHistoryImportButton'),
                tooltip: l10n.smsHistoryTitle,
                icon: const Icon(Icons.history),
                onPressed: () => context.push<void>(AppRoutes.smsHistoryImport),
              ),
            IconButton(
              tooltip: l10n.smsPasteTitle,
              icon: const Icon(Icons.content_paste_go_outlined),
              onPressed: _paste,
            ),
          ],
        ),
        body: Column(
          children: [
            MobileMoneySmsInboxCard(
              onActivated: () => _show(l10n.mobileMoneySmsActivated),
            ),
            Expanded(child: _body(pending)),
          ],
        ),
      ),
    );
  }

  Widget _body(AsyncValue<List<SmsImport>> pending) {
    final l10n = context.l10n;
    return switch (pending) {
      AsyncData(:final value) => _list(
        value.where((s) => !_busy.contains(s.id)).toList(),
      ),
      AsyncError() => Center(
        child: Text(
          l10n.smsInboxLoadError,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _list(List<SmsImport> items) {
    final l10n = context.l10n;
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.inbox_outlined,
        message: l10n.smsInboxEmpty,
        action: FilledButton.tonalIcon(
          onPressed: _paste,
          icon: const Icon(Icons.content_paste_go_outlined),
          label: Text(l10n.smsPasteTitle),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final sms = items[index];
        return SmsImportCard(
          key: ValueKey(sms.id),
          sms: sms,
          chosenCategory: _chosen[sms.id],
          onChooseCategory: (category) =>
              setState(() => _chosen[sms.id] = category),
          onAccept: (category) => _accept(sms, category),
          onIgnore: () => _ignore(sms),
        );
      },
    );
  }

  Future<void> _paste() async {
    final result = await context.push<bool>(AppRoutes.smsPaste);
    if (!mounted || result != true) return;
    _show(context.l10n.smsPasteImported);
  }

  Future<void> _accept(SmsImport sms, Category? category) async {
    final l10n = context.l10n;
    setState(() => _busy.add(sms.id));
    try {
      final created = await ref
          .read(smsImportRepositoryProvider)
          .accept(sms.id, categoryId: category?.id);
      _chosen.remove(sms.id);
      if (!mounted) return;
      _showUndo(l10n.smsInboxAccepted, sms.id, created);
    } on NoActiveCategoryException {
      if (mounted) _show(l10n.smsInboxNoActiveCategory);
    } on ArgumentError {
      // Catégorie choisie archivée entre-temps : on revient à la suggestion.
      _chosen.remove(sms.id);
      if (mounted) _show(l10n.smsInboxNoActiveCategory);
    } on StateError {
      if (mounted) _show(l10n.smsInboxGone);
    } finally {
      if (mounted) setState(() => _busy.remove(sms.id));
    }
  }

  Future<void> _ignore(SmsImport sms) async {
    final l10n = context.l10n;
    setState(() => _busy.add(sms.id));
    try {
      await ref.read(smsImportRepositoryProvider).markIgnored(sms.id);
      if (mounted) _showUndo(l10n.smsInboxIgnored, sms.id, const []);
    } on StateError {
      if (mounted) _show(l10n.smsInboxGone);
    } finally {
      if (mounted) setState(() => _busy.remove(sms.id));
    }
  }

  void _show(String message) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _undo(String id, List<String> transactionIds) async {
    try {
      await ref
          .read(smsImportRepositoryProvider)
          .undoDecision(id, transactionIds: transactionIds);
    } on StateError {
      if (mounted) _show(context.l10n.smsInboxGone);
    }
  }

  /// Message avec « Annuler » pendant 5 secondes (D8 de la phase 4.5).
  void _showUndo(String message, String id, List<String> transactionIds) {
    final l10n = context.l10n;
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(
            label: l10n.transactionsUndo,
            onPressed: () => _undo(id, transactionIds),
          ),
        ),
      );
  }
}

/// Une opération détectée : ce que dit le SMS, la catégorie proposée, et
/// les boutons Valider / Ignorer (D2, D4, D7 de la phase 4.5).
class SmsImportCard extends ConsumerStatefulWidget {
  const SmsImportCard({
    required this.sms,
    required this.chosenCategory,
    required this.onChooseCategory,
    required this.onAccept,
    required this.onIgnore,
    super.key,
  });

  final SmsImport sms;
  final Category? chosenCategory;
  final ValueChanged<Category> onChooseCategory;
  final ValueChanged<Category?> onAccept;
  final VoidCallback onIgnore;

  @override
  ConsumerState<SmsImportCard> createState() => _SmsImportCardState();
}

class _SmsImportCardState extends ConsumerState<SmsImportCard> {
  bool _showSms = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final detected = widget.sms.detected;
    final incoming = detected.direction == MobileMoneyDirection.incoming;
    final cash = isCashMovement(detected.kind);
    final signed = incoming ? detected.amount : -detected.amount;
    final when = DateFormat.yMMMd(locale)
        .add_Hm()
        .format(detected.occurredAt.toLocal());
    final rawBody = widget.sms.rawBody;

    final Category? category = cash
        ? null
        : widget.chosenCategory ??
              ref.watch(_suggestedCategoryProvider(widget.sms)).value;
    final categoryLoading =
        !cash &&
        widget.chosenCategory == null &&
        ref.watch(_suggestedCategoryProvider(widget.sms)).isLoading;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l10n.smsKind(detected.kind.name)} · '
                          '${l10n.smsOperator(detected.mobileOperator.name)}',
                          style: theme.textTheme.titleSmall,
                        ),
                        if (detected.counterparty case final name?)
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        Text(
                          when,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatSigned(signed, locale),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: incoming ? AppColors.of(context).income : null,
                        ),
                      ),
                      if (detected.fees.isPositive)
                        Text(
                          l10n.smsInboxFees(detected.fees.format(locale)),
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (cash)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  l10n.smsInboxCashNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              _CategoryChip(
                category: category,
                loading: categoryLoading,
                onTap: () => _chooseCategory(detected),
              ),
            if (_showSms && rawBody != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8, right: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  rawBody,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 4,
              children: [
                if (rawBody != null)
                  TextButton(
                    onPressed: () => setState(() => _showSms = !_showSms),
                    child: Text(
                      _showSms ? l10n.smsInboxHideSms : l10n.smsInboxShowSms,
                    ),
                  ),
                TextButton(
                  onPressed: widget.onIgnore,
                  child: Text(l10n.smsInboxIgnore),
                ),
                FilledButton(
                  onPressed: !cash && category == null
                      ? null
                      : () => widget.onAccept(widget.chosenCategory),
                  child: Text(l10n.smsInboxAccept),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseCategory(ParsedMobileMoneySms detected) async {
    final type = categoryTypeOf(detected.direction);
    final chosen = await showModalBottomSheet<Category>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _CategorySheet(type: type),
    );
    if (chosen != null) widget.onChooseCategory(chosen);
  }
}

/// Catégorie proposée ; toucher pour en choisir une autre.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.loading,
    required this.onTap,
  });

  final Category? category;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (loading) {
      return const SizedBox(
        height: 32,
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final category = this.category;
    final name = category?.displayName(l10n) ?? l10n.smsInboxNoCategory;
    return Semantics(
      button: true,
      label: l10n.smsInboxCategory(name),
      excludeSemantics: true,
      child: ActionChip(
        key: const Key('smsCategoryChip'),
        onPressed: onTap,
        avatar: CircleAvatar(
          backgroundColor: category == null ? null : Color(category.color),
          foregroundColor: Colors.white,
          child: Icon(
            category == null
                ? CategoryIcons.fallback
                : CategoryIcons.resolve(category.icon),
            size: 14,
          ),
        ),
        label: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Liste des catégories actives du type, pour changer avant de valider.
class _CategorySheet extends ConsumerWidget {
  const _CategorySheet({required this.type});

  final CategoryType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final categories = ref.watch(categoriesByTypeProvider(type));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                l10n.smsInboxChooseCategory,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: switch (categories) {
                AsyncData(:final value) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final category in value)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Color(category.color),
                          foregroundColor: Colors.white,
                          child: Icon(
                            CategoryIcons.resolve(category.icon),
                            size: 20,
                          ),
                        ),
                        title: Text(category.displayName(l10n)),
                        onTap: () => Navigator.of(context).pop(category),
                      ),
                  ],
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton « À valider » de l'écran Transactions, avec le nombre en attente
/// (D1 de la phase 4.5).
class SmsInboxButton extends ConsumerWidget {
  const SmsInboxButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pendingSmsCountProvider).value ?? 0;
    return IconButton(
      key: const Key('smsInboxButton'),
      tooltip: context.l10n.smsInboxOpen(count),
      onPressed: () => context.push(AppRoutes.smsInbox),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.inbox_outlined),
      ),
    );
  }
}
