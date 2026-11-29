// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/intake_session.dart';
import '../l10n.dart';

/// Floating status card: whose turn it is and what to do now, plus the mic toggle.
/// Green dot = "speak now"; it is the one signal the ASHA has to learn.
class VoiceStatusBar extends StatelessWidget {
  const VoiceStatusBar({
    super.key,
    required this.agent,
    required this.language,
    required this.userSpeaking,
    required this.micEnabled,
    required this.onToggleMic,
  });

  final AgentActivity agent;
  final AppLanguage language;
  final bool userSpeaking;
  final bool micEnabled;
  final VoidCallback onToggleMic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = AppPalette.of(context);
    final (
      String label,
      String hint,
      Color color,
      bool pulse,
    ) = switch (agent) {
      _ when !micEnabled => (
        language.tr('muted'),
        language.tr('hint_muted'),
        scheme.error,
        false,
      ),
      _ when userSpeaking => (
        language.tr('you_speaking'),
        language.tr('hint_you'),
        p.success,
        true,
      ),
      AgentActivity.speaking => (
        language.tr('speaking'),
        language.tr('hint_speaking'),
        p.accent,
        true,
      ),
      AgentActivity.thinking => (
        language.tr('thinking'),
        language.tr('hint_thinking'),
        scheme.tertiary,
        true,
      ),
      AgentActivity.listening => (
        language.tr('hint_listening'),
        language.tr('listening'),
        p.success,
        false,
      ),
      AgentActivity.waiting => (
        language.tr('waiting'),
        language.tr('hint_waiting'),
        p.muted,
        false,
      ),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line),
        boxShadow: [
          BoxShadow(
            color: p.ink.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          _PulseDot(color: color, active: pulse),
          const SizedBox(width: 14),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(color: color),
                  ),
                  Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                  ),
                ],
              ),
            ),
          ),
          Tooltip(
            message: micEnabled ? language.tr('mute') : language.tr('unmute'),
            child: Material(
              color: micEnabled ? p.ink : scheme.errorContainer,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onToggleMic,
                child: SizedBox.square(
                  dimension: 48,
                  child: Icon(
                    micEnabled ? Icons.mic_rounded : Icons.mic_off_rounded,
                    color: micEnabled ? p.onInk : scheme.onErrorContainer,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color, required this.active});
  final Color color;
  final bool active;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PulseDot old) {
    super.didUpdateWidget(old);
    widget.active ? _c.repeat(reverse: true) : _c.animateTo(0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: widget.color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: widget.color.withValues(alpha: 0.45),
            blurRadius: 6 + 10 * _c.value,
            spreadRadius: 2 + 4 * _c.value,
          ),
        ],
      ),
    ),
  );
}
