import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/empty_state.dart';
import '../../debts/data/debt_repository.dart';
import '../data/person_repository.dart';
import '../domain/person.dart';

/// Résultat du formulaire, affiché par l'écran Personnes (D8 et D9 de la
/// phase 2.1). Fermer sans résultat (retour, aucun changement) n'affiche
/// rien.
sealed class PersonFormResult {
  const PersonFormResult();
}

/// La personne [id] a été ajoutée (choisie au retour dans le formulaire
/// de dette, D11 de la phase 2.2).
final class PersonAdded extends PersonFormResult {
  const PersonAdded(this.id);

  final String id;
}

final class PersonUpdated extends PersonFormResult {
  const PersonUpdated();
}

/// La personne [id] a été supprimée (logiquement) : « Annuler » possible.
final class PersonDeleted extends PersonFormResult {
  const PersonDeleted(this.id);

  final String id;
}

/// La personne modifiée n'existe plus.
final class PersonGone extends PersonFormResult {
  const PersonGone();
}

/// Écran plein d'ajout ou de modification d'une personne : nom, téléphone
/// (D4 de la phase 2.1). Se ferme avec un [PersonFormResult], ou sans
/// résultat.
class PersonFormScreen extends ConsumerStatefulWidget {
  const PersonFormScreen({super.key, this.personId});

  /// Personne à modifier ; `null` pour un ajout.
  final String? personId;

  @override
  ConsumerState<PersonFormScreen> createState() => _PersonFormScreenState();
}

class _PersonFormScreenState extends ConsumerState<PersonFormScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _nameMissing = false;
  bool _phoneInvalid = false;
  bool _saving = false;

  /// Personne modifiée, telle que chargée.
  Person? _original;

  /// La personne à modifier n'existe pas ou plus à l'ouverture (D9).
  bool _gone = false;

  bool get _editing => widget.personId != null;

  bool get _loading => _editing && _original == null && !_gone;

  @override
  void initState() {
    super.initState();
    if (widget.personId case final id?) _load(id);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _load(String id) async {
    final person = await ref.read(personRepositoryProvider).findById(id);
    if (!mounted) return;
    setState(() {
      if (person == null) {
        _gone = true;
        return;
      }
      _original = person;
      _nameController.text = person.name;
      _phoneController.text = person.phone ?? '';
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = normalizePersonName(_nameController.text);
    final phone = parsePhone(_phoneController.text);
    setState(() {
      _nameMissing = name.isEmpty;
      _phoneInvalid = !phone.valid;
    });
    if (name.isEmpty || !phone.valid) return;

    final original = _original;
    if (original != null &&
        original.name == name &&
        original.phone == phone.phone) {
      // Aucun changement : rien n'est écrit (D9).
      context.pop();
      return;
    }

    setState(() => _saving = true);
    final errorText = context.l10n.personFormSaveError;
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(personRepositoryProvider);
    final PersonFormResult result;
    try {
      if (original == null) {
        final added = await repository.add(name: name, phone: phone.phone);
        result = PersonAdded(added.id);
      } else {
        final updated = await repository.update(
          id: original.id,
          name: name,
          phone: phone.phone,
        );
        result = updated ? const PersonUpdated() : const PersonGone();
      }
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
      return;
    }
    if (!mounted) return;
    context.pop(result);
  }

  /// Supprime la personne, sans confirmation : l'écran Personnes propose
  /// « Annuler » (D8). Refusé si elle a des dettes (D9 de la phase 2.2).
  Future<void> _delete() async {
    final original = _original;
    if (_saving || original == null) return;
    setState(() => _saving = true);
    final blockedText = context.l10n.personDeleteBlocked;
    final messenger = ScaffoldMessenger.of(context);
    if (await ref.read(debtRepositoryProvider).hasDebts(original.id)) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(blockedText)));
      return;
    }
    final deleted = await ref
        .read(personRepositoryProvider)
        .delete(original.id);
    if (!mounted) return;
    context.pop(deleted ? PersonDeleted(original.id) : const PersonGone());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = _saving || _loading || _gone;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _editing ? l10n.personFormEditTitle : l10n.personFormNewTitle,
        ),
        actions: [
          if (_editing && !_gone)
            IconButton(
              tooltip: l10n.commonDelete,
              onPressed: busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          if (!_gone)
            TextButton(
              onPressed: busy ? null : _save,
              child: Text(l10n.personFormSave),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _gone
          ? EmptyState(
              icon: Icons.person_off_outlined,
              message: l10n.peopleGone,
            )
          : _loading
          ? const Center(child: CircularProgressIndicator())
          : _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = context.l10n;
    // Aide « homonyme » en direct, sans bloquer l'enregistrement (D6).
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    final name = _nameController.text;
    final homonym =
        name.trim().isNotEmpty &&
        hasHomonymIn(people, name, exceptId: _original?.id);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        TextField(
          key: const Key('personNameField'),
          controller: _nameController,
          autofocus: !_editing,
          maxLength: Person.maxNameLength,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: l10n.personFormName,
            errorText: _nameMissing ? l10n.personFormNameRequired : null,
            helperText: homonym ? l10n.personFormHomonym : null,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() => _nameMissing = false),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('personPhoneField'),
          controller: _phoneController,
          maxLength: Person.maxPhoneLength,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.personFormPhone,
            errorText: _phoneInvalid ? l10n.personFormPhoneInvalid : null,
            prefixIcon: const Icon(Icons.phone_outlined),
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) {
            if (_phoneInvalid) setState(() => _phoneInvalid = false);
          },
          onSubmitted: (_) => _save(),
        ),
      ],
    );
  }
}
