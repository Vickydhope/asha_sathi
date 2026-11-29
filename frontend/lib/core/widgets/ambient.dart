// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Warm ivory page with three soft, slowly drifting colour blobs
/// (blush peach top-left, pale rose top-right, calm teal bottom).
class AmbientBackground extends StatefulWidget {
  // `height` is kept for call sites from the earlier sky design; the blobs cover the page.
  const AmbientBackground({super.key, required this.child, this.height = 520});

  final Widget child;
  final double height;

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget blob(Color color, double w, double h, Alignment at, double phase) =>
        Align(
          alignment: at,
          child: AnimatedBuilder(
            animation: _drift,
            builder: (_, child) {
              final t = (_drift.value + phase) % 1.0;
              return Transform.translate(
                offset: Offset(16 * t, -14 * t),
                child: child,
              );
            },
            child: Container(
              width: w,
              height: h,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    color.withValues(alpha: 0.85),
                    color.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        );
    return ColoredBox(
      color: p.background,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                children: [
                  blob(p.peach, 460, 460, const Alignment(-1.25, -1.2), 0),
                  blob(p.roseSoft, 420, 420, const Alignment(1.25, -0.95), 0.3),
                  blob(p.successSoft, 560, 420, const Alignment(0, 1.35), 0.6),
                ],
              ),
            ),
          ),
          Positioned.fill(child: widget.child),
        ],
      ),
    );
  }
}

final RegExp _devanagari = RegExp(r'[ऀ-ॿ]');

/// Caption style for small labels: spaced-out caps for Latin text only, since
/// letter-spacing splits Devanagari vowel signs from their consonants.
TextStyle? capsStyle(BuildContext context, String text, Color color) {
  final base = Theme.of(context).textTheme.labelSmall?.copyWith(color: color);
  return _devanagari.hasMatch(text)
      ? base?.copyWith(letterSpacing: 0, fontSize: 12)
      : base;
}

/// Rose pill with a sparkle, above the hero headline.
class EyebrowPill extends StatelessWidget {
  const EyebrowPill(this.text, {super.key, this.icon = Icons.auto_awesome});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: p.roseSoft.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.rose.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: p.rose),
            const SizedBox(width: 6),
          ],
          Text(text.toUpperCase(), style: capsStyle(context, text, p.rose)),
        ],
      ),
    );
  }
}

/// Section label: a short rose rule with a small uppercase caption under it.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 2,
          decoration: BoxDecoration(gradient: p.brandGradient),
        ),
        const SizedBox(height: 8),
        Text(text.toUpperCase(), style: capsStyle(context, text, p.muted)),
      ],
    );
  }
}

/// Brand mark: rose-gradient heart badge, "Saathi", optional subtitle.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.subtitle});
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: p.brandGradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: p.rose.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.favorite_rounded,
            size: 22,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Saathi',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: p.muted,
                  letterSpacing: 0.3,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Text painted with the rose brand gradient (headline highlight).
class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => p.brandGradient.createShader(rect),
      child: Text(text, style: style, textAlign: textAlign),
    );
  }
}

/// Frosted card: translucent white, soft rose border and shadow.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: p.line),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: p.ink.withValues(alpha: 0.06),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: p.rose.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: p.glass,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
