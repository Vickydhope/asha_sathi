import '../../../../core/error/result.dart';
import '../entities/intake_session.dart';

/// Gets a LiveKit URL + token (from the token server, so no keys live in the app).
abstract interface class ConnectionRepository {
  Future<Result<ConnectionConfig>> fetchConfig(
    AppLanguage language, {
    String? ashaId,
    VoiceSettings voice = const VoiceSettings(),
    String? patientId,
  });
}
