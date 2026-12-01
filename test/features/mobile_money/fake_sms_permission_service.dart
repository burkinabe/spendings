import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';

/// Faux service de permissions SMS : [current] est l'état lu par `status()`,
/// [onRequest] la réponse de l'utilisateur à la demande système.
class FakeSmsPermissionService implements SmsPermissionService {
  FakeSmsPermissionService({
    this.current = SmsPermissionStatus.denied,
    this.onRequest = SmsPermissionStatus.granted,
  });

  SmsPermissionStatus current;
  SmsPermissionStatus onRequest;

  /// Si non nul, levé par toutes les méthodes (plugin absent…).
  Object? error;

  int statusCalls = 0;
  int requestCalls = 0;
  int openSettingsCalls = 0;

  @override
  Future<SmsPermissionStatus> status() async {
    statusCalls++;
    if (error case final e?) throw e;
    return current;
  }

  @override
  Future<SmsPermissionStatus> request() async {
    requestCalls++;
    if (error case final e?) throw e;
    current = onRequest;
    return current;
  }

  @override
  Future<bool> openSettings() async {
    openSettingsCalls++;
    if (error case final e?) throw e;
    return true;
  }
}
