import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../../settings/data/settings_repository.dart';
import '../data/mobile_money_sms_providers.dart';
import '../data/sms_permission_service.dart';

/// Ouvre l'écran d'explication et renvoie `true` si la lecture des SMS a
/// été activée. L'appelant affiche le SnackBar de confirmation (D4 de la
/// phase 4.6).
Future<bool> openMobileMoneySmsActivation(BuildContext context) async =>
    await context.push<bool>(AppRoutes.mobileMoneySms) ?? false;

/// Explication avant toute demande de permission, puis activation (D3–D5 de
/// la phase 4.6). Se ferme avec `true` une fois activée, `false` sur
/// « Plus tard ».
class MobileMoneySmsScreen extends ConsumerStatefulWidget {
  const MobileMoneySmsScreen({super.key});

  @override
  ConsumerState<MobileMoneySmsScreen> createState() =>
      _MobileMoneySmsScreenState();
}

class _MobileMoneySmsScreenState extends ConsumerState<MobileMoneySmsScreen> {
  late final AppLifecycleListener _lifecycle;

  /// Vrai pendant l'aller-retour vers les réglages Android (D5).
  bool _awaitingSettings = false;
  bool _busy = false;
  bool _denied = false;

  /// La demande a échoué côté système (plugin absent, erreur Android) : on
  /// le dit et on laisse réessayer, au lieu de rester bloqué.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mobileMoneySmsTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.sms_outlined,
                size: 48,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.mobileMoneySmsHeadline,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            _Point(
              icon: Icons.filter_alt_outlined,
              text: l10n.mobileMoneySmsPointSenders,
            ),
            _Point(
              icon: Icons.phone_android_outlined,
              text: l10n.mobileMoneySmsPointLocal,
            ),
            _Point(
              icon: Icons.task_alt_outlined,
              text: l10n.mobileMoneySmsPointValidation,
            ),
            _Point(
              icon: Icons.toggle_off_outlined,
              text: l10n.mobileMoneySmsPointDisable,
            ),
            if (_failed) ...[
              const SizedBox(height: 8),
              Text(
                l10n.mobileMoneySmsRequestError,
                key: const Key('mobileMoneySmsError'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ] else if (_denied) ...[
              const SizedBox(height: 8),
              Text(
                l10n.mobileMoneySmsDenied,
                key: const Key('mobileMoneySmsDenied'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _allow,
              child: Text(l10n.mobileMoneySmsAllow),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: Text(l10n.mobileMoneySmsLater),
            ),
          ],
        ),
      ),
    );
  }

  SmsPermissionService get _permissions =>
      ref.read(smsPermissionServiceProvider);

  Future<void> _allow() async {
    setState(() {
      _busy = true;
      _denied = false;
      _failed = false;
    });
    final SmsPermissionStatus status;
    try {
      status = await _permissions.request();
    } on Object catch (error, stack) {
      _reportFailure(error, stack);
      return;
    }
    if (!mounted) return;
    switch (status) {
      case SmsPermissionStatus.granted:
        await _finish();
      case SmsPermissionStatus.denied:
        setState(() {
          _busy = false;
          _denied = true;
        });
      case SmsPermissionStatus.permanentlyDenied:
        setState(() => _busy = false);
        await _offerSettings();
    }
  }

  /// Refus définitif : Android n'affiche plus la demande (D5).
  Future<void> _offerSettings() async {
    final l10n = context.l10n;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.mobileMoneySmsBlockedTitle),
        content: Text(l10n.mobileMoneySmsBlockedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.mobileMoneySmsOpenSettings),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (open != true) {
      setState(() => _denied = true);
      return;
    }
    _awaitingSettings = true;
    try {
      await _permissions.openSettings();
    } on Object catch (error, stack) {
      _awaitingSettings = false;
      _reportFailure(error, stack);
    }
  }

  /// Retour des réglages Android : termine l'activation si la permission a
  /// été accordée entre-temps (D5).
  Future<void> _onResume() async {
    if (!_awaitingSettings) return;
    _awaitingSettings = false;
    final SmsPermissionStatus status;
    try {
      status = await _permissions.status();
    } on Object catch (error, stack) {
      _reportFailure(error, stack);
      return;
    }
    if (!mounted) return;
    if (status == SmsPermissionStatus.granted) {
      await _finish();
    } else {
      setState(() => _denied = true);
    }
  }

  void _reportFailure(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'mobile_money',
        context: ErrorDescription('while requesting SMS permissions'),
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = true;
    });
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    await ref.read(settingsRepositoryProvider).setMobileMoneySmsEnabled(true);
    ref.invalidate(smsPermissionGrantedProvider);
    if (mounted) Navigator.of(context).pop(true);
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
