/// Pure-Dart view of the live intake session.
///
/// [S] is the renderer's surface type, so the domain stays free of Flutter and
/// A2UI renderer types while the data layer still hands real surfaces to the UI.
enum ConnectionStatus { disconnected, connecting, connected, failed }

enum AgentActivity { waiting, listening, thinking, speaking }

/// Visit language. The name is the code the agent and token server use.
enum AppLanguage { hi, mr, en }

class ConnectionConfig {
  const ConnectionConfig({
    required this.url,
    required this.token,
    this.language = AppLanguage.hi,
  });
  final String url;
  final String token;
  final AppLanguage language;
}

class IntakeSession<S> {
  const IntakeSession({
    this.status = ConnectionStatus.disconnected,
    this.language = AppLanguage.hi,
    this.agent = AgentActivity.waiting,
    this.micEnabled = true,
    this.userSpeaking = false,
    this.surfaces = const [],
    this.agentCaption = '',
    this.notice,
    this.userCaption = '',
    this.error,
  });

  final ConnectionStatus status;
  final AppLanguage language;
  final AgentActivity agent;
  final bool micEnabled;
  final bool userSpeaking;
  final List<S> surfaces;

  /// Latest live transcript lines (agent speech / what the ASHA said).
  final String agentCaption;
  final String userCaption;

  /// Why the last visit ended (`saved`, `idle`, `max_duration`, `hidden`), shown once on the start screen.
  final String? notice;
  final String? error;

  IntakeSession<S> copyWith({
    ConnectionStatus? status,
    AppLanguage? language,
    AgentActivity? agent,
    bool? micEnabled,
    bool? userSpeaking,
    List<S>? surfaces,
    String? agentCaption,
    String? userCaption,
    String? Function()? error,
  }) => IntakeSession(
    status: status ?? this.status,
    language: language ?? this.language,
    agent: agent ?? this.agent,
    micEnabled: micEnabled ?? this.micEnabled,
    userSpeaking: userSpeaking ?? this.userSpeaking,
    surfaces: surfaces ?? this.surfaces,
    agentCaption: agentCaption ?? this.agentCaption,
    userCaption: userCaption ?? this.userCaption,
    error: error != null ? error() : this.error,
  );
}
