import '../../../../core/error/result.dart';
import '../entities/intake_session.dart';

abstract interface class IntakeSessionRepository<S> {
  IntakeSession<S> get session;
  Stream<IntakeSession<S>> get sessions;
  Future<Result<void>> connect(ConnectionConfig config);
  Future<Result<void>> setMicEnabled(bool enabled);

  /// Keep the mic off while the agent speaks (the user's own mute still wins).
  void setMuteWhileAgentSpeaks(bool on);

  /// Language for the next visit (chosen in Settings).
  void setLanguage(AppLanguage language);

  /// Ends the visit. [notice] says why (shown on the start screen).
  Future<void> disconnect({String? notice});
}
