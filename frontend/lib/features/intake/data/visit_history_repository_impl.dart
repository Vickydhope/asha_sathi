import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/result.dart';
import '../domain/entities/intake_session.dart';
import '../domain/entities/visit_history.dart';
import '../domain/repositories/visit_history_repository.dart';

// ---- wire models (shape of backend/token_server.py responses) -> entities ----

class AshaModel {
  const AshaModel(this.json);
  final Map<String, dynamic> json;

  AshaProfile toEntity() => AshaProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    village: (json['village'] as String?) ?? '',
  );
}

class VisitSummaryModel {
  const VisitSummaryModel(this.json);
  final Map<String, dynamic> json;

  VisitSummary toEntity() => VisitSummary(
    id: json['id'] as String,
    patientName: json['patient_name'] as String,
    village: (json['village'] as String?) ?? '',
    date: DateTime.parse(json['created_at'] as String).toLocal(),
    riskLevel: (json['risk_level'] as String?) ?? 'normal',
    nextVisit: DateTime.parse(json['next_visit'] as String),
    month: (json['month'] as num?)?.toInt(),
    patientId: (json['patient_id'] as String?) ?? '',
  );
}

class PatientHistoryModel {
  const PatientHistoryModel(this.json);
  final Map<String, dynamic> json;

  PatientHistory toEntity() {
    final p = json['patient'] as Map<String, dynamic>;
    return PatientHistory(
      patient: PatientInfo(
        id: p['id'] as String,
        name: p['name'] as String,
        village: (p['village'] as String?) ?? '',
        age: (p['age'] as num?)?.toInt(),
        currentMonth: (p['current_month'] as num?)?.toInt(),
        ancCheckups: (p['anc_checkups'] as num?)?.toInt() ?? 0,
      ),
      visits: [
        for (final v in json['visits'] as List)
          VisitDetailModel(v as Map<String, dynamic>).toEntity(),
      ],
    );
  }
}

class VisitDetailModel {
  const VisitDetailModel(this.json);
  final Map<String, dynamic> json;

  VisitDetail toEntity() {
    final record = json['record'] as Map<String, dynamic>;
    final s = record['state'] as Map<String, dynamic>;
    final risk = (record['risk'] as Map<String, dynamic>?) ?? const {};
    final sys = s['bp_systolic'], dia = s['bp_diastolic'];
    List<String> strings(Object? v) =>
        (v as List?)?.whereType<String>().toList() ?? const [];
    return VisitDetail(
      summary: VisitSummaryModel({...json, 'month': s['pregnancy_month']})
          .toEntity(),
      age: (s['age'] as num?)?.toInt(),
      checkups: (s['anc_checkups_done'] as num?)?.toInt(),
      bp: sys == null ? null : '$sys/${dia ?? '?'}',
      hb: (s['hb'] as num?)?.toDouble(),
      weightKg: (s['weight_kg'] as num?)?.toDouble(),
      dangerSigns: strings(s['danger_sign_labels']),
      medicines: (s['medicines_summary'] as String?) ?? '',
      deliveryPlace: s['delivery_place'] as String?,
      riskReasons: strings(risk['reasons']),
      riskAction: (risk['action'] as String?) ?? '',
      records: strings(record['records']),
    );
  }
}

// ---- repositories ----

class VisitHistoryRepositoryImpl implements VisitHistoryRepository {
  VisitHistoryRepositoryImpl(this._dio, {required this.apiBase});

  final Dio _dio;

  /// Base of the API, e.g. `http://localhost:3000/api/` (same origin as the token endpoint).
  final Uri apiBase;

  Future<Result<T>> _get<T>(String path, T Function(dynamic data) parse) async {
    try {
      final res = await _dio.getUri<dynamic>(apiBase.resolve(path));
      return Result.success(parse(res.data));
    } on DioException catch (e) {
      final body = e.response?.data;
      return Result.failure(
        Failure(
          body is Map && body['error'] is String
              ? body['error'] as String
              : 'Server unreachable',
        ),
      );
    } on Object catch (e) {
      return Result.failure(Failure('Bad server response: $e'));
    }
  }

  @override
  Future<Result<List<AshaProfile>>> ashas() => _get(
    'ashas',
    (d) => [
      for (final j in d as List)
        AshaModel(j as Map<String, dynamic>).toEntity(),
    ],
  );

  @override
  Future<Result<List<VisitSummary>>> recentVisits(String ashaId) => _get(
    'visits?asha=${Uri.encodeQueryComponent(ashaId)}&limit=20',
    _summaries,
  );

  @override
  Future<Result<List<VisitSummary>>> upcomingVisits(String ashaId) => _get(
    'upcoming?asha=${Uri.encodeQueryComponent(ashaId)}&limit=50',
    _summaries,
  );

  @override
  Future<Result<PatientHistory>> patientHistory(String patientId) => _get(
    'patients/${Uri.encodeComponent(patientId)}',
    (d) => PatientHistoryModel(d as Map<String, dynamic>).toEntity(),
  );

  static List<VisitSummary> _summaries(dynamic d) => [
    for (final j in d as List)
      VisitSummaryModel(j as Map<String, dynamic>).toEntity(),
  ];

  @override
  Future<Result<bool>> voiceReady() =>
      _get('health', (d) => (d as Map)['keys_set'] == true);

  @override
  Future<Result<VisitDetail>> visit(String id) => _get(
    'visits/${Uri.encodeComponent(id)}',
    (d) => VisitDetailModel(d as Map<String, dynamic>).toEntity(),
  );
}

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._prefs);

  static const _key = 'asha_id';
  final SharedPreferences _prefs;

  @override
  String? get ashaId => _prefs.getString(_key);

  @override
  Future<void> setAshaId(String id) => _prefs.setString(_key, id);

  static const _languageKey = 'language';

  @override
  AppLanguage? get language =>
      AppLanguage.values.asNameMap()[_prefs.getString(_languageKey)];

  @override
  Future<void> setLanguage(AppLanguage language) =>
      _prefs.setString(_languageKey, language.name);

  static const _voiceKey = 'voice_provider';
  static const _speakerKey = 'voice_speaker';
  static const _paceKey = 'voice_pace';
  static const _hinglishKey = 'voice_hinglish';
  static const _muteKey = 'mute_while_speaking';

  @override
  VoiceSettings get voice => VoiceSettings(
    provider:
        VoiceProvider.values.asNameMap()[_prefs.getString(_voiceKey)] ??
        VoiceProvider.auto,
    speaker: _prefs.getString(_speakerKey),
    pace: _prefs.getDouble(_paceKey),
    hinglish: _prefs.getBool(_hinglishKey) ?? false,
    muteWhileSpeaking: _prefs.getBool(_muteKey) ?? true,
  );

  @override
  Future<void> setVoice(VoiceSettings v) async {
    await _prefs.setString(_voiceKey, v.provider.name);
    final speaker = v.speaker, pace = v.pace;
    await (speaker == null
        ? _prefs.remove(_speakerKey)
        : _prefs.setString(_speakerKey, speaker));
    await (pace == null
        ? _prefs.remove(_paceKey)
        : _prefs.setDouble(_paceKey, pace));
    await _prefs.setBool(_hinglishKey, v.hinglish);
    await _prefs.setBool(_muteKey, v.muteWhileSpeaking);
  }
}
