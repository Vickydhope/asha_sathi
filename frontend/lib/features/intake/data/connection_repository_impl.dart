import 'package:dio/dio.dart';

import '../../../core/error/result.dart';
import '../domain/entities/intake_session.dart';
import '../domain/repositories/connection_repository.dart';

/// Wire shape of `GET /api/token`.
class TokenResponseModel {
  const TokenResponseModel({required this.url, required this.token});

  factory TokenResponseModel.fromJson(Map<String, dynamic> json) =>
      TokenResponseModel(
        url: json['url'] as String,
        token: json['token'] as String,
      );

  final String url;
  final String token;

  ConnectionConfig toEntity(AppLanguage language) =>
      ConnectionConfig(url: url, token: token, language: language);
}

class ConnectionRepositoryImpl implements ConnectionRepository {
  ConnectionRepositoryImpl(this._dio, {required this.endpoint});

  final Dio _dio;
  final Uri endpoint;

  @override
  Future<Result<ConnectionConfig>> fetchConfig(
    AppLanguage language, {
    String? ashaId,
    VoiceSettings voice = const VoiceSettings(),
    String? patientId,
  }) async {
    try {
      // The token carries the language and the ASHA id (her patient list) for the agent.
      final uri = endpoint.replace(
        queryParameters: {
          ...endpoint.queryParameters,
          'lang': language.name,
          'asha': ?ashaId,
          // Started from a woman's card: the agent opens on her form.
          'patient': ?patientId,
          // Only what Settings changed; the server's .env covers the rest.
          ...switch (voice.provider) {
            VoiceProvider.auto => const <String, String>{},
            VoiceProvider.sarvam => {
              'voice': 'sarvam',
              'speaker': ?voice.speaker,
              'pace': ?voice.pace?.toStringAsFixed(2),
            },
            VoiceProvider.livekit => {
              'voice': 'livekit',
              if (voice.hinglish) 'stt': 'multi',
            },
          },
        },
      );
      final res = await _dio.getUri<Map<String, dynamic>>(uri);
      return Result.success(
        TokenResponseModel.fromJson(res.data!).toEntity(language),
      );
    } on DioException catch (e) {
      // 503 + {"error": "..."} when the server has no LiveKit keys.
      final body = e.response?.data;
      final msg = body is Map && body['error'] is String
          ? body['error'] as String
          : 'Token server unreachable at $endpoint';
      return Result.failure(Failure(msg));
    } on Object catch (e) {
      return Result.failure(Failure('Bad token response: $e'));
    }
  }
}
