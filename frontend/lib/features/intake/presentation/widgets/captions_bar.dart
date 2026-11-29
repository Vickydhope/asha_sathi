// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Live captions: what the assistant said and what was heard from the ASHA,
/// so she can check the transcription in a noisy household.
class CaptionsBar extends StatelessWidget {
  const CaptionsBar({
    super.key,
    required this.agent,
    required this.user,
    this.userLabel = 'You',
  });

  final String agent;
  final String user;

  /// "You" in the visit language.
  final String userLabel;

  @override
  Widget build(BuildContext context) {
    if (agent.isEmpty && user.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = AppPalette.of(context);
    // Floating card, like the status card at the top.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.line),
                boxShadow: [
                  BoxShadow(
                    color: p.ink.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (user.isNotEmpty)
                    _Line(
                      icon: Icons.person_rounded,
                      who: userLabel,
                      text: user,
                      color: p.muted,
                    ),
                  if (agent.isNotEmpty)
                    _Line(
                      icon: Icons.support_agent_rounded,
                      who: 'Saathi',
                      text: agent,
                      color: p.accent,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.who,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String who;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$who: ',
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: text),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
