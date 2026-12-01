import 'package:flutter_test/flutter_test.dart';
import 'package:intake_app/core/error/result.dart';
import 'package:intake_app/features/intake/domain/entities/intake_session.dart';
import 'package:intake_app/features/intake/domain/entities/visit_history.dart';
import 'package:intake_app/features/intake/domain/repositories/visit_history_repository.dart';
import 'package:intake_app/features/intake/presentation/bloc/home_bloc.dart';

class _History implements VisitHistoryRepository {
  @override
  Future<Result<List<AshaProfile>>> ashas() async => const Result.success([
    AshaProfile(id: 'asha-meena', name: 'Meena Kumari', village: 'Shivpur'),
    AshaProfile(id: 'asha-sunanda', name: 'Sunanda Patil', village: 'Rampur'),
  ]);

  @override
  Future<Result<List<VisitSummary>>> recentVisits(String ashaId) async =>
      const Result.success([]);

  @override
  Future<Result<List<VisitSummary>>> upcomingVisits(String ashaId) async =>
      Result.success([
        VisitSummary(
          id: 'v1',
          patientName: 'Sunita Devi',
          village: 'Rampur',
          date: DateTime(2026, 11, 28),
          riskLevel: 'urgent',
          nextVisit: DateTime(2026, 12, 1),
        ),
      ]);

  @override
  Future<Result<VisitDetail>> visit(String id) => throw UnimplementedError();

  @override
  Future<Result<PatientHistory>> patientHistory(String patientId) =>
      throw UnimplementedError();

  @override
  Future<Result<bool>> voiceReady() async => const Result.success(true);
}

class _Profile implements ProfileRepository {
  _Profile(this.ashaId);
  @override
  String? ashaId;
  @override
  Future<void> setAshaId(String id) async => ashaId = id;
  @override
  AppLanguage? language;
  @override
  Future<void> setLanguage(AppLanguage l) async => language = l;
  @override
  VoiceSettings voice = const VoiceSettings();
  @override
  Future<void> setVoice(VoiceSettings v) async => voice = v;
}

Future<HomeState> _loaded(HomeBloc bloc) async {
  bloc.add(const HomeRefreshRequested());
  return bloc.stream.firstWhere((s) => !s.loading && s.ashas.isNotEmpty);
}

void main() {
  test('first launch selects the first Saathi and remembers it', () async {
    final profile = _Profile(null);
    final bloc = HomeBloc(_History(), profile);
    final s = await _loaded(bloc);
    expect(s.profile?.id, 'asha-meena');
    expect(profile.ashaId, 'asha-meena');
    await bloc.close();
  });

  test('an existing choice is kept', () async {
    final bloc = HomeBloc(_History(), _Profile('asha-sunanda'));
    final s = await _loaded(bloc);
    expect(s.profile?.id, 'asha-sunanda');
    expect(s.upcoming.single.patientName, 'Sunita Devi'); // due list loaded too
    await bloc.close();
  });

  test(
    'a remembered profile that no longer exists falls back to the first',
    () async {
      final bloc = HomeBloc(_History(), _Profile('asha-gone'));
      expect((await _loaded(bloc)).profile?.id, 'asha-meena');
      await bloc.close();
    },
  );
}
