import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/ambient.dart';
import '../../domain/entities/intake_session.dart';
import '../bloc/intake_bloc.dart';
import '../catalog/anc_catalog.dart';
import '../l10n.dart';
import 'captions_bar.dart';
import 'voice_status_bar.dart';

/// The live visit, inline on the start page under the mic: status, timer, captions,
/// the current step (agent-driven A2UI form) and the live record panel.
class LiveVisitCard extends StatelessWidget {
  const LiveVisitCard({
    super.key,
    required this.session,
    required this.onToggleMic,
    required this.onEnd,
  });
  final IntakeSession<Surface> session;
  final VoidCallback onToggleMic;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final p = AppPalette.of(context);
    final theme = Theme.of(context);
    final panel = s.surfaces.where((x) => x.id == panelSurfaceId).firstOrNull;
    final steps = s.surfaces.where((x) => x.id != panelSurfaceId).toList();
    final record = panel == null
        ? null
        : A2uiSurface(key: ObjectKey(panel), surface: panel);
    final current = _Steps(steps: steps, language: s.language);

    return _EndWhenHidden(
      child: GlassCard(
        radius: 28,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: p.rose,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.language.tr('live_capture').toUpperCase(),
                    style: capsStyle(
                      context,
                      s.language.tr('live_capture'),
                      p.rose,
                    ),
                  ),
                ),
                const _Elapsed(),
                if (s.voiceLabel.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  _VoiceChip(label: s.voiceLabel, fallback: s.voiceFallback),
                ],
              ],
            ),
            Divider(height: 24, color: p.line),
            VoiceStatusBar(
              agent: s.agent,
              language: s.language,
              userSpeaking: s.userSpeaking,
              micEnabled: s.micEnabled,
              onToggleMic: onToggleMic,
            ),
            const SizedBox(height: 12),
            CaptionsBar(
              agent: s.agentCaption,
              user: s.userCaption,
              userLabel: s.language.tr('you'),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, c) => c.maxWidth >= 860
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: current),
                        const SizedBox(width: 20),
                        SizedBox(
                          width: 380,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SectionLabel(s.language.tr('live_record')),
                              const SizedBox(height: 14),
                              ?record,
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (record != null) ...[
                          record,
                          const SizedBox(height: 20),
                        ],
                        current,
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onEnd,
                icon: Icon(
                  Icons.call_end_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                label: Text(s.language.tr('end_visit')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// mm:ss since the visit started.
class _Elapsed extends StatefulWidget {
  const _Elapsed();

  @override
  State<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends State<_Elapsed> {
  var _seconds = 0;
  late final Timer _tick = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() => _seconds++),
  );

  @override
  void initState() {
    super.initState();
    _tick; // start ticking
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Duration(seconds: _seconds);
    String two(int n) => n.toString().padLeft(2, '0');
    return Text(
      '${two(d.inMinutes)}:${two(d.inSeconds % 60)}',
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: AppPalette.of(context).muted,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Ends the visit if the app/tab stays hidden for a minute: a forgotten visit would keep the mic
/// streaming (billed per second). Brief switches (checking another app) don't end it.
class _EndWhenHidden extends StatefulWidget {
  const _EndWhenHidden({required this.child});
  final Widget child;

  static const grace = Duration(seconds: 60);

  @override
  State<_EndWhenHidden> createState() => _EndWhenHiddenState();
}

class _EndWhenHiddenState extends State<_EndWhenHidden> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: () => _timer ??= Timer(_EndWhenHidden.grace, () {
      if (mounted) {
        context.read<IntakeBloc>().add(
          const IntakeDisconnectRequested(notice: 'hidden'),
        );
      }
    }),
    onShow: () {
      _timer?.cancel();
      _timer = null;
    },
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle; // start listening
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Steps extends StatelessWidget {
  const _Steps({required this.steps, required this.language});
  final List<Surface> steps;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return _EmptyState(language: language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(language.tr('current_step')),
        const SizedBox(height: 14),
        for (final step in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              child: A2uiSurface(key: ObjectKey(step), surface: step),
            ),
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.language});
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(
            language.tr('empty_title'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: p.background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.record_voice_over_rounded,
                  size: 20,
                  color: p.accent,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    language.tr('empty_example'),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Which voice this visit runs on; amber when Sarvam dropped out and LiveKit took over.
class _VoiceChip extends StatelessWidget {
  const _VoiceChip({required this.label, required this.fallback});
  final String label;
  final bool fallback;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = fallback
        ? (scheme.tertiaryContainer, scheme.onTertiaryContainer)
        : (p.roseSoft, p.rose);
    return Tooltip(
      message: fallback
          ? 'Sarvam is unavailable; the visit continues on LiveKit'
          : 'Voice used for this visit',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              fallback ? Icons.warning_amber_rounded : Icons.graphic_eq_rounded,
              size: 14,
              color: fg,
            ),
            const SizedBox(width: 4),
            // Fixed max width: only the title stretches, so the chip stays at the end.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: fg, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
