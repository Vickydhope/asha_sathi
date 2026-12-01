// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/ambient.dart';
import '../../domain/entities/intake_session.dart';
import '../../domain/entities/visit_history.dart';
import '../bloc/home_bloc.dart';
import '../bloc/intake_bloc.dart';
import '../catalog/anc_catalog.dart';
import '../l10n.dart';
import '../widgets/live_visit_card.dart';
import 'patient_page.dart';
import 'visit_detail_page.dart';

/// Start screen: one big breathing mic in the middle. Language, Saathi profile and
/// settings open as pop-ups; recent visits sit below.
class ConnectPage extends StatelessWidget {
  const ConnectPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<IntakeBloc, IntakeSession<Surface>>(
      listenWhen: (a, b) =>
          a.status != b.status || (b.error != null && a.error != b.error),
      listener: (context, s) {
        if (s.status == ConnectionStatus.connected && s.error != null) {
          // Stays up long enough to read (e.g. "voice service is out of credits").
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(s.error!),
              duration: const Duration(seconds: 12),
              showCloseIcon: true,
            ),
          );
        } else if (s.status == ConnectionStatus.connected) {
          // Bring the mic and the live card into view.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final c = _micKey.currentContext;
            if (c != null && c.mounted) {
              Scrollable.ensureVisible(
                c,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
              );
            }
          });
        } else if (s.status == ConnectionStatus.disconnected) {
          // A visit just ended: show it under Recent visits, and say why it ended.
          context.read<HomeBloc>().add(const HomeRefreshRequested());
          if (s.notice case final String n) {
            toast(context, s.language.tr('notice_$n'));
          }
        }
      },
      builder: (context, s) {
        final language = s.language;
        final busy = s.status == ConnectionStatus.connecting;
        final live = s.status == ConnectionStatus.connected;
        final error = s.status == ConnectionStatus.failed ? s.error : null;
        void start() {
          final ashaId = context.read<HomeBloc>().state.profile?.id;
          if (ashaId == null) {
            toast(context, language.tr('choose_profile'));
            showProfileSheet(context);
            return;
          }
          context.read<IntakeBloc>().add(
            IntakeStartRequested(language, ashaId: ashaId),
          );
        }

        return Scaffold(
          body: AmbientBackground(
            child: SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _Header(language: language),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                          child: Column(
                            children: [
                              _Hero(language: language),
                              const SizedBox(height: 40),
                              _MicButton(
                                key: _micKey,
                                busy: busy,
                                live: live,
                                onPressed: live
                                    ? () => context.read<IntakeBloc>().add(
                                        const IntakeDisconnectRequested(),
                                      )
                                    : start,
                                label: language.bi(
                                  live ? 'end_visit' : 'start',
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (busy || live) const _Waveform(),
                              const SizedBox(height: 10),
                              Text(
                                busy
                                    ? language.tr('starting')
                                    : language.tr(live ? 'listening' : 'start'),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: busy || live
                                          ? AppPalette.of(context).rose
                                          : null,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                language.tr(
                                  live ? 'tap_to_end' : 'tap_to_start',
                                ),
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: AppPalette.of(context).muted,
                                    ),
                              ),
                              if (error != null) ...[
                                const SizedBox(height: 16),
                                _ErrorNote(error),
                              ],
                              // The visit itself slides open here, under the mic.
                              AnimatedSize(
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                                alignment: Alignment.topCenter,
                                child: live
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 20),
                                        child: LiveVisitCard(
                                          session: s,
                                          onToggleMic: () => context
                                              .read<IntakeBloc>()
                                              .add(const IntakeMicToggled()),
                                          onEnd: () =>
                                              context.read<IntakeBloc>().add(
                                                const IntakeDisconnectRequested(),
                                              ),
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                              const SizedBox(height: 32),
                              _Switchers(
                                language: language,
                                busy: busy,
                                live: live,
                              ),
                              const SizedBox(height: 26),
                              _ValuePills(language: language),
                              const SizedBox(height: 32),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 768,
                                ),
                                child: _TrySaying(language: language),
                              ),
                              const SizedBox(height: 48),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 768,
                                ),
                                child: _RecentVisits(
                                  language: language,
                                  wide: MediaQuery.sizeOf(context).width >= 900,
                                  onSettings: () => showProfileSheet(context),
                                ),
                              ),
                              const SizedBox(height: 36),
                              Text(
                                language.tr('footer_note'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppPalette.of(context).muted
                                          .withValues(alpha: 0.85),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

final _micKey = GlobalKey();

/// Gentle bottom toast (plum pill).
void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
}

// ---------------------------------------------------------------------------
// Header: brand, voice status pill, settings
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({required this.language});
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1024),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
          child: Row(
            children: [
              Wordmark(subtitle: language.tr('brand_subtitle')),
              const Spacer(),
              if (MediaQuery.sizeOf(context).width >= 560) ...[
                _VoiceStatusPill(language: language),
                const SizedBox(width: 10),
              ],
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => showSettingsSheet(context),
                icon: Icon(
                  Icons.settings_outlined,
                  size: 18,
                  color: AppPalette.of(context).rose,
                ),
                label: Text(language.tr('settings')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Honest replacement for an "offline ready" badge: whether the server has voice set up.
class _VoiceStatusPill extends StatelessWidget {
  const _VoiceStatusPill({required this.language});
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (a, b) => a.voiceReady != b.voiceReady,
      builder: (context, h) {
        if (h.voiceReady == null) return const SizedBox.shrink();
        final ok = h.voiceReady!;
        final color = ok ? p.success : scheme.error;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: ok ? p.successSoft : scheme.errorContainer,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: 0.15)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                language.tr(ok ? 'voice_ready' : 'voice_unavailable'),
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Hero
// ---------------------------------------------------------------------------

class _Hero extends StatelessWidget {
  const _Hero({required this.language});
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 640;
    final headline =
        (wide ? theme.textTheme.displaySmall : theme.textTheme.headlineLarge)
            ?.copyWith(height: 1.18);
    return Column(
      children: [
        EyebrowPill(language.tr('top_badge')),
        const SizedBox(height: 20),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Column(
            key: ValueKey(language),
            children: [
              Text(
                language.tr('hero_line1'),
                textAlign: TextAlign.center,
                style: headline,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  Text(language.tr('hero_l2_prefix'), style: headline),
                  GradientText(
                    language.tr('hero_l2_highlight'),
                    style: headline,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            language.tr('hero_sub'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: AppPalette.of(context).muted,
              height: 1.55,
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorNote extends StatelessWidget {
  const _ErrorNote(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.key_off_rounded, color: scheme.onErrorContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mic button: breathing halo when idle, ripples while connecting
// ---------------------------------------------------------------------------

class _MicButton extends StatefulWidget {
  const _MicButton({
    super.key,
    required this.busy,
    this.live = false,
    required this.onPressed,
    required this.label,
  });
  final bool busy;

  /// A visit is running: ripples + stop square, and a tap ends it.
  final bool live;
  final VoidCallback onPressed;
  final String label;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton> with TickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  )..repeat(reverse: true);
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  bool get _active => widget.busy || widget.live;

  @override
  void didUpdateWidget(covariant _MicButton old) {
    super.didUpdateWidget(old);
    _active ? _ripple.repeat() : _ripple.stop();
  }

  @override
  void dispose() {
    _breathe.dispose();
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final size = MediaQuery.sizeOf(context).width >= 640 ? 128.0 : 112.0;
    Widget ring(double phase) => AnimatedBuilder(
      animation: _ripple,
      builder: (_, _) {
        final t = (_ripple.value + phase) % 1.0;
        return Transform.scale(
          scale: 0.95 + 0.67 * t,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: p.roseLight.withValues(alpha: 0.6 * (1 - t)),
                width: 2,
              ),
            ),
          ),
        );
      },
    );
    return SizedBox.square(
      dimension: size * 1.7,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!_active)
            AnimatedBuilder(
              animation: _breathe,
              builder: (_, _) => Transform.scale(
                scale: 1 + 0.14 * _breathe.value,
                child: Container(
                  width: size * 1.15,
                  height: size * 1.15,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: p.brandGradient,
                    boxShadow: [
                      BoxShadow(
                        color: p.rose.withValues(alpha: 0.25),
                        blurRadius: 24,
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.background.withValues(
                      alpha: 0.55 + 0.27 * _breathe.value,
                    ),
                  ),
                ),
              ),
            )
          else ...[
            ring(0),
            ring(0.5),
          ],
          Semantics(
            button: true,
            label: widget.label,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: p.brandGradient,
                boxShadow: [
                  BoxShadow(
                    color: p.rose.withValues(alpha: _active ? 0.55 : 0.42),
                    blurRadius: _active ? 50 : 40,
                    offset: const Offset(0, 18),
                    spreadRadius: -10,
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.busy ? null : widget.onPressed,
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: Container(
                            margin: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                        ),
                        _active
                            ? Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              )
                            : Icon(
                                Icons.mic_rounded,
                                size: size * 0.4,
                                color: Colors.white,
                              ),
                      ],
                    ),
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

/// Animated voice bars while the visit connects.
class _Waveform extends StatefulWidget {
  const _Waveform();

  @override
  State<_Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<_Waveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  )..repeat(reverse: true);
  static const _heights = [16.0, 28.0, 20.0, 32.0, 24.0, 28.0, 16.0];
  static const _phases = [0.05, 0.18, 0.30, 0.12, 0.42, 0.22, 0.35];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 32,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _heights.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Transform.scale(
                  scaleY:
                      0.32 +
                      0.68 * (((_c.value + _phases[i]) % 1.0 - 0.5).abs() * 2),
                  child: Container(
                    width: 6,
                    height: _heights[i],
                    decoration: BoxDecoration(
                      color: i.isEven ? p.rose : p.roseLight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Language / profile switcher cards and value pills
// ---------------------------------------------------------------------------

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.length == 1) {
    return parts.first.characters.take(2).toString().toUpperCase();
  }
  return (parts.first.characters.first + parts.last.characters.first)
      .toUpperCase();
}

class _Switchers extends StatelessWidget {
  const _Switchers({
    required this.language,
    required this.busy,
    this.live = false,
  });
  final AppLanguage language;
  final bool busy;

  /// The running visit belongs to the current Saathi, so her profile can't change mid-visit.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final langCard = _SwitchCard(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: p.roseSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.language_rounded, color: p.rose, size: 20),
      ),
      label: language.tr('language'),
      value: languageName(language),
      action: language.tr('change'),
      onTap: busy ? null : () => showLanguageSheet(context),
    );
    final profileCard = BlocBuilder<HomeBloc, HomeState>(
      builder: (context, h) => _SwitchCard(
        leading: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [p.peach, p.roseSoft]),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.rose.withValues(alpha: 0.15)),
          ),
          child: Text(
            h.profile == null ? '?' : initials(h.profile!.name),
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: p.rose, fontWeight: FontWeight.w800),
          ),
        ),
        label: language.tr('profile'),
        value: h.profile?.name ?? language.tr('choose_profile'),
        action: language.tr('change'),
        onTap: busy || live ? null : () => showProfileSheet(context),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 576),
      child: LayoutBuilder(
        builder: (context, c) => c.maxWidth >= 520
            ? Row(
                children: [
                  Expanded(child: langCard),
                  const SizedBox(width: 12),
                  Expanded(child: profileCard),
                ],
              )
            : Column(
                children: [langCard, const SizedBox(height: 12), profileCard],
              ),
      ),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.leading,
    required this.label,
    required this.value,
    required this.action,
    this.onTap,
  });

  final Widget leading;
  final String label;
  final String value;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: p.muted,
                    letterSpacing: 0.2,
                  ),
                ),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: p.roseSoft.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              action,
              style: theme.textTheme.labelMedium?.copyWith(
                color: p.rose,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ValuePills extends StatelessWidget {
  const _ValuePills({required this.language});
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget pill(IconData icon, Color color, String key) => DecoratedBox(
      decoration: BoxDecoration(
        color: p.glass,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.line),
        boxShadow: [
          BoxShadow(color: p.ink.withValues(alpha: 0.04), blurRadius: 6),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Text(
              language.tr(key),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        pill(Icons.description_outlined, p.rose, 'vp1'),
        pill(Icons.health_and_safety_outlined, p.rose, 'vp2'),
        pill(Icons.task_alt_rounded, p.success, 'vp3'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Pop-ups: language, Saathi profile, settings (manual connect)
// ---------------------------------------------------------------------------

Future<void> _sheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required WidgetBuilder body,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: AppPalette.of(context).ink.withValues(alpha: 0.35),
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final p = AppPalette.of(dialogContext);
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleLarge),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: p.background,
                      ),
                      tooltip: MaterialLocalizations.of(dialogContext)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: Icon(Icons.close_rounded, color: p.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Flexible(
                  child: SingleChildScrollView(child: body(dialogContext)),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A selectable row in a pop-up: highlighted border + check when selected.
class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.leading,
    required this.title,
    this.subtitle,
    required this.selected,
    this.onTap,
  });
  final Widget? leading;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected
              ? p.roseSoft.withValues(alpha: 0.35)
              : p.background.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: selected ? p.rose : p.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: p.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        gradient: p.brandGradient,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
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

void showLanguageSheet(BuildContext context) {
  final intake = context.read<IntakeBloc>();
  final current = intake.state.language;
  const subtitles = {
    AppLanguage.en: 'Pan-India ANC terms',
    AppLanguage.mr: 'महाराष्ट्र आशा गृहभेटीसाठी',
    AppLanguage.hi: 'आशा गृह-भ्रमण और ANC रजिस्टर',
  };
  const names = {
    AppLanguage.en: 'English',
    AppLanguage.mr: 'मराठी (Marathi)',
    AppLanguage.hi: 'हिन्दी (Hindi)',
  };
  _sheet(
    context,
    title: current.tr('lang_title'),
    subtitle: current.tr('lang_desc'),
    body: (dialogContext) => Column(
      children: [
        for (final l in const [AppLanguage.en, AppLanguage.mr, AppLanguage.hi])
          _OptionTile(
            leading: null,
            title: names[l]!,
            subtitle: subtitles[l],
            selected: l == current,
            onTap: () {
              intake.add(IntakeLanguageChanged(l));
              Navigator.pop(dialogContext);
              toast(context, '${l.tr('lang_switched')} ${languageName(l)}');
            },
          ),
      ],
    ),
  );
}

void showProfileSheet(BuildContext context) {
  final home = context.read<HomeBloc>();
  final lang = context.read<IntakeBloc>().state.language;
  final p = AppPalette.of(context);
  _sheet(
    context,
    title: lang.tr('profile'),
    subtitle: lang.tr('profile_desc'),
    body: (dialogContext) => BlocBuilder<HomeBloc, HomeState>(
      bloc: home,
      builder: (_, h) => Column(
        children: [
          if (h.ashas.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: h.loading
                  ? const LinearProgressIndicator()
                  : Text(
                      h.error ?? '—',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
            ),
          for (final (i, a) in h.ashas.indexed)
            _OptionTile(
              leading: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: a.id == h.ashaId ? p.brandGradient : null,
                  color: a.id == h.ashaId
                      ? null
                      : (i.isEven ? p.peach : p.successSoft),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  initials(a.name),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: a.id == h.ashaId
                        ? Colors.white
                        : (i.isEven ? p.rose : p.success),
                  ),
                ),
              ),
              title: a.name,
              subtitle: 'ASHA · ${a.village}',
              selected: a.id == h.ashaId,
              onTap: () {
                home.add(HomeProfileChosen(a.id));
                Navigator.pop(dialogContext);
                toast(context, '${lang.tr('active_profile')} ${a.name}');
              },
            ),
        ],
      ),
    ),
  );
}

void showSettingsSheet(BuildContext context) {
  final intake = context.read<IntakeBloc>();
  final lang = intake.state.language;
  final url = TextEditingController(
    text: const String.fromEnvironment('LIVEKIT_URL'),
  );
  final token = TextEditingController(
    text: const String.fromEnvironment('LIVEKIT_TOKEN'),
  );
  _sheet(
    context,
    title: lang.tr('settings'),
    subtitle: lang.tr('settings_desc'),
    body: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final p = AppPalette.of(dialogContext);
      var v = intake.voice;
      return StatefulBuilder(
        builder: (context2, setState) {
          void setVoice(VoiceSettings n) {
            setState(() => v = n);
            intake.add(
              IntakeVoiceChanged(n),
            ); // remembered; used by the next visit
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _OptionTile(
                leading: Icon(Icons.language_rounded, color: p.rose),
                title: lang.tr('language'),
                subtitle: languageName(lang),
                selected: false,
                onTap: () {
                  Navigator.pop(dialogContext);
                  showLanguageSheet(context);
                },
              ),
              _OptionTile(
                leading: Icon(Icons.badge_outlined, color: p.rose),
                title: lang.tr('profile'),
                subtitle: context.read<HomeBloc>().state.profile?.name,
                selected: false,
                onTap: () {
                  Navigator.pop(dialogContext);
                  showProfileSheet(context);
                },
              ),
              SwitchListTile(
                secondary: Icon(Icons.mic_off_outlined, color: p.rose),
                title: Text(lang.tr('mute_speaking')),
                subtitle: Text(lang.tr('mute_speaking_desc')),
                value: v.muteWhileSpeaking,
                onChanged: (b) => setVoice(v.copyWith(muteWhileSpeaking: b)),
              ),
              const SizedBox(height: 6),
              Text(
                '${lang.tr('advanced')} · Voice provider',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Speech-to-text and voice for the next visit.',
                style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
              ),
              const SizedBox(height: 12),
              for (final (k, title, sub) in const [
                (
                  VoiceProvider.auto,
                  'Auto',
                  'Server default (.env VOICE_PROVIDER)',
                ),
                (
                  VoiceProvider.sarvam,
                  'Sarvam',
                  'Native Indian voice, Hinglish-aware. Uses LiveKit if the server has no Sarvam key',
                ),
                (
                  VoiceProvider.livekit,
                  'LiveKit Inference',
                  'Deepgram + Inworld; needs only the LiveKit keys',
                ),
              ]) ...[
                _OptionTile(
                  leading: Icon(
                    Icons.record_voice_over_outlined,
                    color: p.rose,
                  ),
                  title: title,
                  subtitle: sub,
                  selected: k == v.provider,
                  onTap: () => setVoice(v.copyWith(provider: k)),
                ),
                if (k == v.provider && k == VoiceProvider.sarvam)
                  _VoiceOptions(
                    children: [
                      DropdownButtonFormField<String?>(
                        initialValue: v.speaker,
                        decoration: const InputDecoration(labelText: 'Speaker'),
                        items: [
                          const DropdownMenuItem(
                            child: Text('Server default (.env SARVAM_SPEAKER)'),
                          ),
                          for (final s in sarvamSpeakers)
                            DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (s) =>
                            setVoice(v.copyWith(speaker: () => s)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Speed ${(v.pace ?? 1.0).toStringAsFixed(2)}×',
                        style: theme.textTheme.labelLarge,
                      ),
                      Slider(
                        value: v.pace ?? 1.0,
                        min: 0.5,
                        max: 2.0,
                        divisions: 30,
                        label: '${(v.pace ?? 1.0).toStringAsFixed(2)}×',
                        onChanged: (x) =>
                            setState(() => v = v.copyWith(pace: x)),
                        // Save once the drag ends, not on every frame.
                        onChangeEnd: (x) => setVoice(v.copyWith(pace: x)),
                      ),
                    ],
                  ),
                if (k == v.provider && k == VoiceProvider.livekit)
                  _VoiceOptions(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Hinglish speech recognition'),
                        subtitle: const Text(
                          'Deepgram "multi" for mixed Hindi-English. No Marathi',
                        ),
                        value: v.hinglish,
                        onChanged: (b) => setVoice(v.copyWith(hinglish: b)),
                      ),
                    ],
                  ),
              ],
              if (v.provider == VoiceProvider.livekit) ...[
                const SizedBox(height: 6),
                Text(
                  '${lang.tr('advanced')} · ${lang.tr('manual')}',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  lang.tr('manual_desc'),
                  style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: url,
                  decoration: const InputDecoration(
                    labelText: 'LiveKit URL',
                    hintText: 'wss://xxxx.livekit.cloud',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: token,
                  decoration: const InputDecoration(labelText: 'Token'),
                  obscureText: true,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    intake.add(
                      IntakeConnectRequested(
                        ConnectionConfig(
                          url: url.text,
                          token: token.text,
                          language: lang,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.link_rounded),
                  label: Text(lang.bi('connect')),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(lang.tr('done')),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Sarvam Bulbul v3 female voices (the token server accepts the same list).
const sarvamSpeakers = [
  'ishita',
  'ritu',
  'pooja',
  'simran',
  'kavya',
  'shreya',
  'priya',
  'neha',
];

/// The selected provider's own options, indented under its tile.
class _VoiceOptions extends StatelessWidget {
  const _VoiceOptions({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 4, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

// ---------------------------------------------------------------------------
// Recent visits (this Saathi's saved visits)
// ---------------------------------------------------------------------------

/// Her visits in two tabs: Upcoming (her due list) and Recent, with an "Urgent only" filter.
class _RecentVisits extends StatefulWidget {
  const _RecentVisits({
    required this.language,
    required this.wide,
    required this.onSettings,
  });
  final AppLanguage language;
  final bool wide;
  final VoidCallback onSettings;

  @override
  State<_RecentVisits> createState() => _RecentVisitsState();
}

enum _Filter { none, today, overdue, urgent }

class _RecentVisitsState extends State<_RecentVisits> {
  int _tab = 0; // 0 = upcoming, 1 = recent
  _Filter _filter = _Filter.none;

  static bool _urgent(VisitSummary v) => v.riskLevel == 'urgent';
  static DateTime get _today => DateUtils.dateOnly(DateTime.now());
  static bool _dueToday(VisitSummary v) =>
      DateUtils.dateOnly(v.nextVisit) == _today;
  static bool _overdue(VisitSummary v) =>
      DateUtils.dateOnly(v.nextVisit).isBefore(_today);

  bool _matches(VisitSummary v) => switch (_filter) {
    _Filter.none => true,
    _Filter.today => _dueToday(v),
    _Filter.overdue => _overdue(v),
    _Filter.urgent => _urgent(v),
  };

  /// Today strip tiles: toggle their filter and show the Upcoming tab.
  void _pick(BuildContext context, _Filter f) {
    setState(() {
      _filter = _filter == f ? _Filter.none : f;
      _tab = 0;
    });
    DefaultTabController.of(context).animateTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final language = widget.language;
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return DefaultTabController(
      length: 2,
      child: BlocBuilder<HomeBloc, HomeState>(
        builder: (context, h) {
          final upcoming = _tab == 0;
          final all = upcoming ? h.upcoming : h.visits;
          final shown = all.where(_matches).toList();
          final urgentCount = all.where(_urgent).length;
          final Widget body;
          if (h.profile == null && !h.loading) {
            body = OutlinedButton.icon(
              onPressed: widget.onSettings,
              icon: const Icon(Icons.badge_outlined),
              label: Text(language.tr('choose_profile')),
            );
          } else if (h.error != null && all.isEmpty) {
            body = Row(
              children: [
                Expanded(
                  child: Text(
                    h.error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
                TextButton(
                  onPressed: () => context.read<HomeBloc>().add(
                    const HomeRefreshRequested(),
                  ),
                  child: Text(language.tr('retry')),
                ),
              ],
            );
          } else if (h.loading && all.isEmpty) {
            body = const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          } else if (shown.isEmpty) {
            body = Text(
              all.isEmpty
                  ? language.tr(upcoming ? 'no_upcoming' : 'no_visits')
                  : language.tr(
                      _filter == _Filter.urgent ? 'no_urgent' : 'no_match',
                    ),
              style: theme.textTheme.bodyLarge?.copyWith(color: p.muted),
            );
          } else {
            body = LayoutBuilder(
              builder: (context, c) {
                final cols = c.maxWidth >= 900
                    ? 3
                    : (c.maxWidth >= 560 ? 2 : 1);
                final w = (c.maxWidth - (cols - 1) * 14) / cols;
                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (final v in shown)
                      SizedBox(
                        width: w,
                        child: _VisitCard(
                          visit: v,
                          language: language,
                          upcoming: upcoming,
                        ),
                      ),
                  ],
                );
              },
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionLabel(language.tr('visits')),
              const SizedBox(height: 14),
              Text(
                h.profile == null
                    ? language.tr('visits')
                    : '${language.tr('visits')} · ${h.profile!.name}',
                style: widget.wide
                    ? theme.textTheme.headlineMedium
                    : theme.textTheme.headlineSmall,
              ),
              if (h.profile != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final (f, n, key, color, icon) in [
                      (
                        _Filter.today,
                        h.upcoming.where(_dueToday).length,
                        'due_today',
                        p.accent,
                        Icons.today_rounded,
                      ),
                      (
                        _Filter.overdue,
                        h.upcoming.where(_overdue).length,
                        'overdue',
                        theme.colorScheme.error,
                        Icons.schedule_rounded,
                      ),
                      (
                        _Filter.urgent,
                        h.upcoming.where(_urgent).length,
                        'urgent',
                        theme.colorScheme.riskColor('urgent'),
                        Icons.priority_high_rounded,
                      ),
                    ]) ...[
                      if (f != _Filter.today) const SizedBox(width: 10),
                      Expanded(
                        child: _StatTile(
                          count: n,
                          label: language.tr(key),
                          color: color,
                          icon: icon,
                          selected: _filter == f,
                          onTap: () => _pick(context, f),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                // Due-today and overdue only mean something on Upcoming.
                onTap: (i) => setState(() {
                  _tab = i;
                  if (i == 1 && _filter != _Filter.urgent) {
                    _filter = _Filter.none;
                  }
                }),
                tabs: [
                  Tab(
                    text:
                        '${language.tr('upcoming_visits')} (${h.upcoming.length})',
                  ),
                  Tab(
                    text:
                        '${language.tr('recent_visits')} (${h.visits.length})',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilterChip(
                avatar: Icon(
                  Icons.priority_high_rounded,
                  size: 18,
                  color: theme.colorScheme.riskColor('urgent'),
                ),
                label: Text(
                  urgentCount > 0
                      ? '${language.tr('urgent_only')} · $urgentCount'
                      : language.tr('urgent_only'),
                ),
                selected: _filter == _Filter.urgent,
                onSelected: (b) =>
                    setState(() => _filter = b ? _Filter.urgent : _Filter.none),
              ),
              const SizedBox(height: 16),
              body,
            ],
          );
        },
      ),
    );
  }
}

/// One tile of the Today strip: a count she can tap to filter her due list.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.count,
    required this.label,
    required this.color,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final int count;
  final String label;
  final Color color;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? color.withValues(alpha: 0.12)
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? color : p.line,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: count > 0 ? color : p.muted,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sample lines in the visit language, so a first-time user knows what to say.
class _TrySaying extends StatelessWidget {
  const _TrySaying({required this.language});
  final AppLanguage language;

  static const _lines = [
    'try_name',
    'try_vitals',
    'try_danger',
    'try_birth',
    'try_confirm',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.record_voice_over_outlined, color: p.rose),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    language.tr('try_saying'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              language.tr('try_hint'),
              style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
            ),
            const SizedBox(height: 14),
            for (final (i, key) in _lines.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.roseSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: p.rose,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        language.tr(key),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Start visit" for one woman; greyed out while a visit is starting or running.
class _StartForButton extends StatelessWidget {
  const _StartForButton({required this.patientId, required this.language});
  final String patientId;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final idle = context.select<IntakeBloc, bool>(
      (b) =>
          b.state.status != ConnectionStatus.connecting &&
          b.state.status != ConnectionStatus.connected,
    );
    return SizedBox(
      width: double.infinity,
      child: FilledButton.tonalIcon(
        onPressed: idle ? () => startVisitFor(context, patientId) : null,
        icon: const Icon(Icons.mic_rounded, size: 18),
        label: Text(language.tr('start')),
      ),
    );
  }
}

/// Start a visit for one woman (from her card or timeline): the agent opens on her form.
/// Does nothing while a visit is already starting or running.
void startVisitFor(BuildContext context, String patientId) {
  final ashaId = context.read<HomeBloc>().state.profile?.id;
  final intake = context.read<IntakeBloc>();
  final status = intake.state.status;
  if (ashaId == null ||
      status == ConnectionStatus.connecting ||
      status == ConnectionStatus.connected) {
    return;
  }
  intake.add(
    IntakeStartRequested(
      intake.state.language,
      ashaId: ashaId,
      patientId: patientId,
    ),
  );
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.language,
    this.upcoming = false,
  });
  final VisitSummary visit;
  final AppLanguage language;

  /// On the Upcoming tab the due date leads: Today / Overdue / the date.
  final bool upcoming;

  DateTime get _due => DateUtils.dateOnly(visit.nextVisit);
  bool get _overdue => _due.isBefore(DateUtils.dateOnly(DateTime.now()));

  String _dueText() {
    if (!upcoming) return shortDate(visit.nextVisit);
    if (_overdue) return '${language.tr('overdue')} · ${shortDate(_due)}';
    if (_due == DateUtils.dateOnly(DateTime.now())) return language.tr('today');
    return shortDate(_due);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final sub = [
      if (visit.village.isNotEmpty) visit.village,
      if (visit.month != null) '${language.tr('month')} ${visit.month}',
    ].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // Upcoming lists women: open her timeline. Recent lists visits: open the visit.
        onTap: () => upcoming && visit.patientId.isNotEmpty
            ? showPatientProfile(context, visit.patientId)
            : showVisitDetail(context, visit.id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: theme.colorScheme.riskContainer(
                      visit.riskLevel,
                    ),
                    foregroundColor: theme.colorScheme.onRiskContainer(
                      visit.riskLevel,
                    ),
                    child: Text(
                      visit.patientName.characters.first.toUpperCase(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visit.patientName,
                          style: theme.textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (sub.isNotEmpty)
                          Text(
                            sub,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: p.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  RiskPill(
                    level: visit.riskLevel,
                    label: language.tr(visit.riskLevel),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.history_rounded, size: 16, color: p.muted),
                  const SizedBox(width: 6),
                  Text(shortDate(visit.date), style: theme.textTheme.bodySmall),
                  const Spacer(),
                  Icon(
                    Icons.event_rounded,
                    size: 16,
                    color: theme.colorScheme.riskColor(visit.riskLevel),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${language.tr('next_due')}: ${_dueText()}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: upcoming && _overdue
                          ? theme.colorScheme.error
                          : null,
                    ),
                  ),
                ],
              ),
              if (upcoming && visit.patientId.isNotEmpty) ...[
                const SizedBox(height: 12),
                _StartForButton(patientId: visit.patientId, language: language),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
