import 'package:permission_handler/permission_handler.dart';

/// Résultat d'une lecture ou d'une demande des permissions SMS (D4, D5 de
/// la phase 4.6).
enum SmsPermissionStatus {
  granted,
  denied,

  /// Refus définitif : Android n'affiche plus la demande, l'utilisateur doit
  /// passer par les réglages de l'app.
  permanentlyDenied,
}

/// Accès aux permissions `RECEIVE_SMS` et `READ_SMS` (D9 de la phase 4.6).
/// Remplacé par un faux dans les tests.
abstract interface class SmsPermissionService {
  /// État actuel, sans rien demander à l'utilisateur.
  Future<SmsPermissionStatus> status();

  /// Affiche la demande système (si Android l'autorise encore).
  Future<SmsPermissionStatus> request();

  /// Ouvre la page de l'app dans les réglages Android ; `false` si
  /// impossible.
  Future<bool> openSettings();
}

/// Implémentation `permission_handler` : `Permission.sms` demande ensemble
/// les permissions SMS déclarées dans le manifeste, soit `RECEIVE_SMS` et
/// `READ_SMS`.
class PermissionHandlerSmsPermissionService implements SmsPermissionService {
  const PermissionHandlerSmsPermissionService();

  @override
  Future<SmsPermissionStatus> status() async =>
      _map(await Permission.sms.status);

  @override
  Future<SmsPermissionStatus> request() async =>
      _map(await Permission.sms.request());

  @override
  Future<bool> openSettings() => openAppSettings();

  static SmsPermissionStatus _map(PermissionStatus status) {
    if (status.isGranted) return SmsPermissionStatus.granted;
    if (status.isPermanentlyDenied) {
      return SmsPermissionStatus.permanentlyDenied;
    }
    return SmsPermissionStatus.denied;
  }
}
