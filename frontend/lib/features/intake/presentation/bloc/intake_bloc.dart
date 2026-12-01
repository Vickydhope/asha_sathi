import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/intake_session.dart';
import '../../domain/repositories/connection_repository.dart';
import '../../domain/repositories/intake_session_repository.dart';
import '../../domain/repositories/visit_history_repository.dart';

typedef Surface = SurfaceModel<ComponentImplementation>;

sealed class IntakeEvent {
  const IntakeEvent();
}

/// Fetch a token from the token server, then connect.
final class IntakeStartRequested extends IntakeEvent {
  const IntakeStartRequested(this.language, {this.ashaId, this.patientId});
  final AppLanguage language;

  /// Which Saathi profile: the agent loads her patient list.
  final String? ashaId;

  /// Started from a woman's card: skip "who is this for?".
  final String? patientId;
}

/// Connect with a URL + token typed on the connect screen.
final class IntakeConnectRequested extends IntakeEvent {
  const IntakeConnectRequested(this.config);
  final ConnectionConfig config;
}

/// Picked in Settings; used by the next visit.
final class IntakeLanguageChanged extends IntakeEvent {
  const IntakeLanguageChanged(this.language);
  final AppLanguage language;
}

/// Picked in Settings; used by the next visit.
final class IntakeVoiceChanged extends IntakeEvent {
  const IntakeVoiceChanged(this.voice);
  final VoiceSettings voice;
}

final class IntakeMicToggled extends IntakeEvent {
  const IntakeMicToggled();
}

final class IntakeDisconnectRequested extends IntakeEvent {
  const IntakeDisconnectRequested({this.notice});

  /// Why (e.g. `hidden` when the app stayed in the background).
  final String? notice;
}

final class _SessionChanged extends IntakeEvent {
  const _SessionChanged(this.session);
  final IntakeSession<Surface> session;
}

/// State is the session itself: connection, voice activity and live surfaces.
@injectable
class IntakeBloc extends Bloc<IntakeEvent, IntakeSession<Surface>> {
  // Full type (not the typedef) so injectable resolves the generic registration.
  IntakeBloc(
    IntakeSessionRepository<SurfaceModel<ComponentImplementation>> session,
    this._connection,
    this._profile,
  ) : _session = session,
      super(session.session) {
    _sub = _session.sessions.listen((s) => add(_SessionChanged(s)));
    on<_SessionChanged>((e, emit) => emit(e.session));
    on<IntakeStartRequested>(_onStart);
    on<IntakeConnectRequested>((e, emit) => _connect(e.config, emit));
    on<IntakeMicToggled>(_onMic);
    on<IntakeLanguageChanged>((e, _) {
      _session.setLanguage(e.language);
      _profile.setLanguage(e.language); // survives a reload
    });
    on<IntakeVoiceChanged>((e, _) {
      _profile.setVoice(e.voice);
      _session.setMuteWhileAgentSpeaks(
        e.voice.muteWhileSpeaking,
      ); // now, even mid-visit
    });
    _session.setMuteWhileAgentSpeaks(_profile.voice.muteWhileSpeaking);
    on<IntakeDisconnectRequested>(
      (e, _) => _session.disconnect(notice: e.notice),
    );
  }

  final IntakeSessionRepository<Surface> _session;
  final ConnectionRepository _connection;
  final ProfileRepository _profile;
  late final StreamSubscription<IntakeSession<Surface>> _sub;

  /// Remembered on this device; read by the Settings sheet.
  VoiceSettings get voice => _profile.voice;

  Future<void> _onStart(
    IntakeStartRequested e,
    Emitter<IntakeSession<Surface>> emit,
  ) async {
    emit(
      state.copyWith(
        status: ConnectionStatus.connecting,
        language: e.language,
        error: () => null,
      ),
    );
    final config = await _connection.fetchConfig(
      e.language,
      ashaId: e.ashaId,
      voice: _profile.voice,
      patientId: e.patientId,
    );
    await config.fold(
      (f) async => emit(
        state.copyWith(status: ConnectionStatus.failed, error: () => f.message),
      ),
      (c) => _connect(c, emit),
    );
  }

  Future<void> _connect(
    ConnectionConfig c,
    Emitter<IntakeSession<Surface>> emit,
  ) async {
    final result = await _session.connect(c);
    result.fold(
      (f) => emit(
        state.copyWith(status: ConnectionStatus.failed, error: () => f.message),
      ),
      (_) {},
    );
  }

  Future<void> _onMic(
    IntakeMicToggled e,
    Emitter<IntakeSession<Surface>> emit,
  ) async {
    final result = await _session.setMicEnabled(!state.micEnabled);
    result.fold((f) => emit(state.copyWith(error: () => f.message)), (_) {});
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}
