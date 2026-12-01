import '../../../../core/error/result.dart';
import '../entities/intake_session.dart';
import '../entities/visit_history.dart';

/// Saved visits and Saathi profiles (server API).
abstract interface class VisitHistoryRepository {
  Future<Result<List<AshaProfile>>> ashas();
  Future<Result<List<VisitSummary>>> recentVisits(String ashaId);

  /// Her due list: each woman's latest visit, soonest (and overdue) next visit first.
  Future<Result<List<VisitSummary>>> upcomingVisits(String ashaId);
  Future<Result<VisitDetail>> visit(String id);

  /// One woman and all her visits, newest first.
  Future<Result<PatientHistory>> patientHistory(String patientId);

  /// Whether the server has voice (LiveKit) configured.
  Future<Result<bool>> voiceReady();
}

/// Which Saathi profile and visit language this device uses (remembered locally).
abstract interface class ProfileRepository {
  String? get ashaId;
  Future<void> setAshaId(String id);
  AppLanguage? get language;
  Future<void> setLanguage(AppLanguage language);
  VoiceSettings get voice;
  Future<void> setVoice(VoiceSettings voice);
}
