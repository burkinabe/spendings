import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/google_account_providers.dart';
import '../domain/google_account.dart';

/// Tuile « Compte Google » des Réglages (D3 de l'étape 5.2) : connexion,
/// compte connecté et déconnexion. Absente hors Android et iOS.
class GoogleAccountTile extends ConsumerStatefulWidget {
  const GoogleAccountTile({super.key});

  @override
  ConsumerState<GoogleAccountTile> createState() => _GoogleAccountTileState();
}

class _GoogleAccountTileState extends ConsumerState<GoogleAccountTile> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(googleAccountServiceProvider).isSupported) {
      return const SizedBox.shrink();
    }
    final account = ref.watch(googleAccountProvider);
    // Tant que l'état n'est pas connu, rien : évite d'afficher « Se
    // connecter » un instant avant la reconnexion silencieuse.
    if (!account.hasValue) return const SizedBox.shrink();
    final l10n = context.l10n;
    final current = account.value;
    if (current == null) {
      return ListTile(
        key: const Key('googleAccountTile'),
        leading: const Icon(Icons.account_circle_outlined),
        title: Text(l10n.accountTitle),
        subtitle: Text(l10n.accountSignedOutSubtitle),
        trailing: FilledButton.tonal(
          key: const Key('googleSignInButton'),
          onPressed: _busy ? null : _signIn,
          child: Text(l10n.accountSignIn),
        ),
      );
    }
    return ListTile(
      key: const Key('googleAccountTile'),
      leading: ExcludeSemantics(child: _Avatar(account: current)),
      title: Text(current.displayName ?? current.email),
      subtitle: Text(
        current.displayName == null ? l10n.accountTitle : current.email,
      ),
      trailing: TextButton(
        key: const Key('googleSignOutButton'),
        onPressed: _busy ? null : _signOut,
        child: Text(l10n.accountSignOut),
      ),
    );
  }

  Future<void> _signIn() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(googleAccountServiceProvider);
    setState(() => _busy = true);
    try {
      await service.signIn();
    } on GoogleAccountException catch (error) {
      final message = switch (error.failure) {
        GoogleAccountFailure.cancelled => null,
        GoogleAccountFailure.network => l10n.accountErrorNetwork,
        GoogleAccountFailure.configuration => l10n.accountErrorConfiguration,
        GoogleAccountFailure.other => l10n.accountErrorOther,
      };
      if (message != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Déconnexion après confirmation ; aucune donnée locale n'est touchée (D5).
  Future<void> _signOut() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(googleAccountServiceProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.accountSignOutTitle),
        content: Text(l10n.accountSignOutBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.accountSignOut),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await service.signOut();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.accountSignedOut)));
  }
}

/// Avatar du compte : photo si disponible, sinon initiale. Décoratif.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.account});

  final GoogleAccount account;

  @override
  Widget build(BuildContext context) {
    final label = (account.displayName ?? account.email).trim();
    final initial = label.isEmpty ? '?' : label.substring(0, 1).toUpperCase();
    final photo = account.photoUrl;
    return CircleAvatar(
      foregroundImage: photo == null ? null : NetworkImage(photo),
      onForegroundImageError: photo == null ? null : (_, _) {},
      child: Text(initial),
    );
  }
}
