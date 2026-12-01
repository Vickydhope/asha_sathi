import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../../core/error/result.dart';
import '../domain/entities/intake_session.dart';
import '../domain/repositories/intake_session_repository.dart';

typedef IntakeSurface = SurfaceModel<ComponentImplementation>;

/// LiveKit <-> A2UI bridge.
///
/// * `a2ui.render` (agent -> app): A2UI v1.0 messages go into [MessageProcessor];
///   A2UI errors come back as structured JSON so the agent can self-correct.
/// * `a2ui.user_action` (app -> agent): every surface action, with the current
///   `a2uiRendererDataModel`, so voice and taps stay in sync.
class IntakeBridge implements IntakeSessionRepository<IntakeSurface> {
  IntakeBridge({
    required List<CatalogImplementation> catalogs,
    AppLanguage language = AppLanguage.hi,
  }) : _catalogs = catalogs, // ignore: prefer_initializing_formals
       _session = IntakeSession(language: language);

  static const renderMethod = 'a2ui.render';
  static const userActionMethod = 'a2ui.user_action';
  static const _agentStateKey = 'lk.agent.state';

  final List<CatalogImplementation> _catalogs;
  final _sessions = StreamController<IntakeSession<IntakeSurface>>.broadcast();
  IntakeSession<IntakeSurface> _session;
  bool _muteWhileAgentSpeaks =
      true; // the Settings default; IntakeBloc applies the saved value
  bool _micLive = false; // what the room's mic track is set to right now

  Room? _room;
  EventsListener<RoomEvent>? _events;
  TranscriptionStreamReceiver? _captions;
  StreamSubscription<ReceivedMessage>? _captionSub;
  MessageProcessor<ComponentImplementation>? _processor;
  String? _agentIdentity;
  String? _endedReason; // from the agent's "saathi.ended" attribute

  @override
  IntakeSession<IntakeSurface> get session => _session;

  @override
  Stream<IntakeSession<IntakeSurface>> get sessions => _sessions.stream;

  void _emit(IntakeSession<IntakeSurface> next) {
    _session = next;
    if (!_sessions.isClosed) _sessions.add(next);
  }

  @override
  Future<Result<void>> connect(ConnectionConfig config) async {
    await disconnect();
    _emit(
      IntakeSession(
        status: ConnectionStatus.connecting,
        language: config.language,
      ),
    );
    final processor = _processor = MessageProcessor<ComponentImplementation>(
      catalogs: _catalogs,
      defaultVersion: A2uiProtocolVersion.v1_0,
      outboundListener: _sendToAgent,
      unifiedOutbound: true,
    );
    processor.model.onSurfaceCreated.subscribe((surface) {
      surface.onError.subscribe(
        (e) => debugPrint('A2UI runtime error ${e.code}: ${e.message}'),
      );
      _emit(_session.copyWith(surfaces: [..._session.surfaces, surface]));
    });
    processor.model.onSurfaceDeleted.subscribe((id) {
      _emit(
        _session.copyWith(
          surfaces: [
            for (final s in _session.surfaces)
              if (s.id != id) s,
          ],
        ),
      );
    });

    final room = _room = Room(
      roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true),
    );
    room.registerRpcMethod(renderMethod, _onRender);
    _events = room.createListener()
      ..on<ParticipantConnectedEvent>((e) => _readAgent(e.participant))
      ..on<ParticipantAttributesChanged>((e) => _readAgent(e.participant))
      ..on<ActiveSpeakersChangedEvent>(
        (e) => _emit(
          _session.copyWith(
            userSpeaking: e.speakers.any((p) => p is LocalParticipant),
          ),
        ),
      )
      // The agent deletes the room when the visit ends (saved, idle, time cap): clean up and go home.
      ..on<RoomDisconnectedEvent>(
        (_) => unawaited(disconnect(notice: _endedReason)),
      );

    // Live captions (`lk.transcription`): useful in a noisy household.
    final captions = _captions = TranscriptionStreamReceiver(room: room);
    _captionSub = captions.messages().listen(
      (m) => _emit(switch (m.content) {
        AgentTranscript(:final text) => _session.copyWith(agentCaption: text),
        UserTranscript(:final text) => _session.copyWith(userCaption: text),
        UserInput() => _session,
      }),
    );

    try {
      await room.connect(config.url.trim(), config.token.trim());
      await room.localParticipant?.setMicrophoneEnabled(true);
      _micLive = true;
      await _announceLanguage(room, config.language);
      await room.startAudio(); // web autoplay policy
      room.remoteParticipants.values.forEach(_readAgent);
      _emit(_session.copyWith(status: ConnectionStatus.connected));
      return const Result.success(null);
    } catch (e) {
      await disconnect();
      _emit(
        _session.copyWith(status: ConnectionStatus.failed, error: () => '$e'),
      );
      return Result.failure(Failure('Could not connect: $e'));
    }
  }

  /// Token-server tokens already carry the language. A manual token may not,
  /// so set it here; that needs the token's canUpdateOwnMetadata grant, and
  /// without it the agent falls back to its DEFAULT_LANGUAGE.
  Future<void> _announceLanguage(Room room, AppLanguage language) async {
    final local = room.localParticipant;
    if (local == null || local.attributes['language'] == language.name) return;
    try {
      await local.setAttributes({'language': language.name});
    } catch (e) {
      debugPrint('Could not set language attribute: $e');
    }
  }

  void _readAgent(Participant p) {
    if (p.attributes['saathi.ended'] case final String r when r.isNotEmpty) {
      _endedReason = r;
    }
    // The agent explains why it stopped (e.g. voice credits exhausted).
    if (p.attributes['saathi.error'] case final String e
        when e.isNotEmpty && e != _session.error) {
      _emit(_session.copyWith(agent: AgentActivity.waiting, error: () => e));
      _syncMicQuietly();
      return;
    }
    final state = p.attributes[_agentStateKey];
    if (p.kind != ParticipantKind.AGENT && state == null) return;
    _agentIdentity = p.identity;
    final activity = switch (state) {
      'listening' => AgentActivity.listening,
      'thinking' => AgentActivity.thinking,
      'speaking' => AgentActivity.speaking,
      _ => AgentActivity.waiting,
    };
    _emit(
      _session.copyWith(
        agent: activity,
        voiceLabel: p.attributes['saathi.voice'],
        voiceFallback: p.attributes['saathi.voice_fallback'] == '1',
      ),
    );
    _syncMicQuietly();
  }

  /// The mic is live when she has it on, except while Saathi speaks with
  /// "mute while Saathi speaks" set, so background noise can't cut her off.
  Future<void> _syncMic() async {
    final live =
        _session.micEnabled &&
        !(_muteWhileAgentSpeaks && _session.agent == AgentActivity.speaking);
    if (live == _micLive) return;
    _micLive = live;
    await _room?.localParticipant?.setMicrophoneEnabled(live);
  }

  void _syncMicQuietly() => unawaited(
    _syncMic().catchError((Object e) => debugPrint('Microphone: $e')),
  );

  /// `a2ui.render` handler: always answers JSON `{ok, errors}`.
  Future<String> _onRender(RpcInvocationData data) async {
    _agentIdentity = data.callerIdentity;
    final processor = _processor;
    if (processor == null) {
      return _renderResult([
        {'code': 'NOT_READY', 'message': 'Renderer is not ready.'},
      ]);
    }
    final Object? payload;
    try {
      payload = jsonDecode(data.payload);
    } on FormatException catch (e) {
      return _renderResult([
        {'code': 'INVALID_JSON', 'message': e.message},
      ]);
    }
    final Object? messages = payload is Map ? payload['messages'] : payload;
    try {
      final errors = processor.processMessagesWithErrors(messages);
      return _renderResult([for (final e in errors) e.toJson()]);
    } on A2uiError catch (e) {
      return _renderResult([
        {'code': e.code, 'message': e.message},
      ]);
    }
  }

  String _renderResult(List<Object?> errors) =>
      jsonEncode({'ok': errors.isEmpty, 'errors': errors});

  /// Outbound A2UI (actions, function calls) -> agent, with the data model.
  void _sendToAgent(RendererToAgentMessage message) {
    // Processing errors are already returned in the `a2ui.render` response.
    if (message is ErrorMessage) return;
    final local = _room?.localParticipant;
    final agent = _agentIdentity;
    if (local == null || agent == null) return;
    final payload = jsonEncode({
      'a2ui': message.toJson(),
      'metadata': {
        'a2uiRendererDataModel': ?_processor?.getRendererDataModel(),
      },
    });
    unawaited(
      local
          .performRpc(
            PerformRpcParams(
              destinationIdentity: agent,
              method: userActionMethod,
              payload: payload,
            ),
          )
          .catchError((Object e) {
            _emit(_session.copyWith(error: () => 'Sync failed: $e'));
            return '';
          }),
    );
  }

  @override
  Future<Result<void>> setMicEnabled(bool enabled) async {
    try {
      _emit(_session.copyWith(micEnabled: enabled));
      await _syncMic();
      return const Result.success(null);
    } catch (e) {
      return Result.failure(Failure('Microphone error: $e'));
    }
  }

  @override
  void setMuteWhileAgentSpeaks(bool on) {
    _muteWhileAgentSpeaks = on;
    _syncMicQuietly();
  }

  @override
  void setLanguage(AppLanguage language) =>
      _emit(_session.copyWith(language: language));

  bool _disconnecting = false;

  @override
  Future<void> disconnect({String? notice}) async {
    // Room deletion by the agent and a tap on End can race; clean up once.
    if (_disconnecting || (_room == null && _processor == null)) return;
    _disconnecting = true;
    try {
      await _teardown();
    } finally {
      _disconnecting = false;
    }
    // Keep the chosen language; carry the reason the visit ended to the start screen.
    _emit(IntakeSession(language: _session.language, notice: notice));
  }

  Future<void> _teardown() async {
    await _captionSub?.cancel();
    await _captions?.dispose();
    await _events?.dispose();
    _room?.unregisterRpcMethod(renderMethod);
    await _room?.disconnect();
    await _room?.dispose();
    _processor?.dispose();
    _events = null;
    _captions = null;
    _captionSub = null;
    _room = null;
    _processor = null;
    _agentIdentity = null;
    _endedReason = null;
    _micLive = false;
  }
}
