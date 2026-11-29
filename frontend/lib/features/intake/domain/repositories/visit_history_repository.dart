import '../../../../core/error/result.dart';
import '../entities/visit_history.dart';

/// Saved visits and Saathi profiles (server API).
abstract interface class VisitHistoryRepository {
  Future<Result<List<AshaProfile>>> ashas();
  Future<Result<List<VisitSummary>>> recentVisits(String ashaId);
  Future<Result<VisitDetail>> visit(String id);

  /// Whether the server has voice (LiveKit) configured.
  Future<Result<bool>> voiceReady();
}

/// Which Saathi profile this device uses (remembered locally).
abstract interface class ProfileRepository {
  String? get ashaId;
  Future<void> setAshaId(String id);
}
