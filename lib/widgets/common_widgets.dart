import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// Sculptural Bento card following `recent.design` concentric superellipse
/// proportions, tone-stepped `SurfaceScope`, ambient corner aura, and subtle
/// top-edge specular sheen.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 26.0,
    this.fill,
    this.glowColor,
    this.glowAlignment = Alignment.topRight,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? fill;
  final Color? glowColor;
  final Alignment glowAlignment;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final level = context.raisedSurfaceLevel;
    final glassOn = LiquidGlassScope.of(context);
    final baseBg = fill ?? level.colorOf(cs);
    final bg = glassOn
        ? baseBg.withValues(alpha: dark ? 0.74 : 0.80)
        : baseBg;

    Widget content = SurfaceScope(
      level: level,
      child: Padding(padding: padding, child: child),
    );

    if (glowColor != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: glowAlignment,
            radius: 1.25,
            colors: [
              glowColor!.withValues(alpha: dark ? 0.20 : 0.14),
              glowColor!.withValues(alpha: 0.0),
            ],
          ),
        ),
        child: content,
      );
    }

    return ClipRSuperellipse(
      borderRadius: AppRadius.all(radius),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: bg,
          shape: RoundedSuperellipseBorder(
            borderRadius: AppRadius.all(radius),
            side: BorderSide(
              color: (dark ? Colors.white : Colors.white).withValues(
                alpha: dark ? 0.11 : 0.72,
              ),
              width: 0.9,
            ),
          ),
        ),
        child: Stack(
          children: [
            content,
            // Subtle top specular hairline for crafted optical depth
            Positioned(
              left: radius * 0.7,
              right: radius * 0.7,
              top: 0,
              height: 0.8,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: dark ? 0.14 : 0.65),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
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

/// Inset-grouped container with clean hairline dividers and generous corners.
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    required this.children,
    this.radius = 26.0,
  });

  final List<Widget> children;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final dividerColor = cs.onSurface.withValues(alpha: dark ? 0.08 : 0.065);
    return SectionCard(
      padding: EdgeInsets.zero,
      radius: radius,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 18),
                child: SizedBox(
                  height: 0.6,
                  child: ColoredBox(color: dividerColor),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.glyph,
    this.glyphColor,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Glyph? glyph;
  final Color? glyphColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final accent = glyphColor ?? cs.primary;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (glyph != null) ...[
            Container(
              width: 32,
              height: 32,
              decoration: ShapeDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withValues(alpha: 0.22),
                    accent.withValues(alpha: 0.10),
                  ],
                ),
                shape: RoundedSuperellipseBorder(
                  borderRadius: AppRadius.all(11),
                  side: BorderSide(
                    color: accent.withValues(alpha: 0.18),
                    width: 0.7,
                  ),
                ),
              ),
              child: Center(
                child: GlyphIcon(glyph!, size: 17, color: accent),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.callout
                      .of(context, emphasized: true)
                      .copyWith(color: cs.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    style: AppTextStyle.caption2
                        .of(context)
                        .copyWith(color: cs.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.glyph,
    this.radius = 20.0,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final Glyph? glyph;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final level = context.raisedSurfaceLevel;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: level.colorOf(cs),
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(radius),
          side: BorderSide(
            color: (dark ? Colors.white : Colors.black).withValues(
              alpha: dark ? 0.07 : 0.04,
            ),
            width: 0.75,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (glyph != null) ...[
                  GlyphIcon(glyph!, size: 13, color: cs.onSurfaceVariant),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: AppTextStyle.caption2
                        .of(context, emphasized: true)
                        .copyWith(color: cs.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: AppTextStyle.headline
                    .of(context, emphasized: true)
                    .copyWith(
                      color: valueColor ?? cs.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PillBadge extends StatelessWidget {
  const PillBadge({
    super.key,
    required this.label,
    this.backgroundColor,
    this.foregroundColor,
    this.dotColor,
    this.pulsing = false,
  });

  final String label;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? dotColor;
  final bool pulsing;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final bg = backgroundColor ?? context.raisedSurfaceLevel.colorOf(cs);
    final fg = foregroundColor ?? cs.onSurfaceVariant;
    return DecoratedBox(
      decoration: ShapeDecoration(color: bg, shape: AppShape.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              PulsingDot(color: dotColor!, active: pulsing, size: 6),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: AppTextStyle.caption2
                  .of(context, emphasized: true)
                  .copyWith(
                    color: fg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    this.glyph,
    this.selected = false,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final Glyph? glyph;
  final bool selected;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final fg = selected ? cs.onPrimary : cs.onSurface;
    return ElasticPress(
      child: Card(
        isSelected: selected,
        fillsSelection: true,
        radius: 15.0,
        padding: EdgeInsets.symmetric(
          horizontal: 8,
          vertical: compact ? 10 : 12,
        ),
        onPressed: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (glyph != null) ...[
              GlyphIcon(
                glyph!,
                size: 18,
                color: selected ? cs.onPrimary : cs.primary,
              ),
              const SizedBox(height: 5),
            ],
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class SmallActionButton extends StatelessWidget {
  const SmallActionButton({
    super.key,
    this.label,
    this.glyph,
    this.primary = false,
    this.destructive = false,
    this.glass = false,
    this.onPressed,
  });

  final String? label;
  final Glyph? glyph;
  final bool primary;
  final bool destructive;
  final bool glass;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final useGlass = glass && LiquidGlassScope.of(context);
    final bg = useGlass
        ? Colors.transparent
        : destructive
        ? cs.errorContainer
        : primary
        ? cs.primary
        : context.raisedSurfaceLevel.colorOf(cs);
    final fg = useGlass
        ? cs.onSurface
        : destructive
        ? cs.onErrorContainer
        : primary
        ? cs.onPrimary
        : cs.onSurface;

    Widget btn = PressSurface(
      fill: bg,
      shape: AppShape.full,
      padding: EdgeInsets.symmetric(
        horizontal: label == null ? 9 : 13,
        vertical: 7.5,
      ),
      minimum: const BoxConstraints(minWidth: 34, minHeight: 34),
      tapTarget: const Size.square(40),
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed!();
            },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (glyph != null) GlyphIcon(glyph!, size: 15, color: fg),
          if (glyph != null && label != null) const SizedBox(width: 5),
          if (label != null)
            Flexible(
              child: Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: fg),
              ),
            ),
        ],
      ),
    );

    if (useGlass) {
      btn = LiquidGlass(
        style: LiquidGlassStyle.regular(cs),
        borderRadius: AppRadius.full,
        child: btn,
      );
    }

    return ElasticPress(enabled: onPressed != null, child: btn);
  }
}

/// Matched-height sculptural action tile used for side-by-side CTA pairs
/// (eliminates uneven multi-line pill button wrapping).
class ActionCardButton extends StatelessWidget {
  const ActionCardButton({
    super.key,
    required this.title,
    this.subtitle,
    required this.glyph,
    this.primary = false,
    required this.onPressed,
  });

  final String title;
  final String? subtitle;
  final Glyph glyph;
  final bool primary;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final bg = primary
        ? cs.primary
        : context.raisedSurfaceLevel.colorOf(cs);
    final fg = primary ? cs.onPrimary : cs.onSurface;
    final subFg = primary
        ? cs.onPrimary.withValues(alpha: 0.78)
        : cs.onSurfaceVariant;

    return ElasticPress(
      child: PressSurface(
        fill: bg,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(18),
          side: primary
              ? BorderSide.none
              : BorderSide(
                  color: (dark ? Colors.white : Colors.black).withValues(
                    alpha: dark ? 0.08 : 0.05,
                  ),
                  width: 0.75,
                ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        onPressed: () {
          HapticFeedback.lightImpact();
          onPressed();
        },
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: ShapeDecoration(
                color: primary
                    ? cs.onPrimary.withValues(alpha: 0.18)
                    : cs.primary.withValues(alpha: 0.14),
                shape: RoundedSuperellipseBorder(
                  borderRadius: AppRadius.all(11),
                ),
              ),
              child: Center(
                child: GlyphIcon(
                  glyph,
                  size: 17,
                  color: primary ? cs.onPrimary : cs.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: fg),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.caption2
                          .of(context)
                          .copyWith(
                            color: subFg,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PulsingDot extends StatefulWidget {
  const PulsingDot({
    super.key,
    required this.color,
    this.active = true,
    this.size = 7,
  });

  final Color color;
  final bool active;
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PulsingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _ctrl.repeat(reverse: true);
      } else {
        _ctrl.stop();
        _ctrl.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final glow = widget.active ? 0.22 + 0.36 * _ctrl.value : 0.0;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: glow > 0
                ? [
                    BoxShadow(
                      color: widget.color.withValues(alpha: glow),
                      blurRadius: 6 + 5 * _ctrl.value,
                      spreadRadius: 1.5 * _ctrl.value,
                    ),
                  ]
                : null,
          ),
        );
      },
    );
  }
}

/// Living multi-orb dynamic aurora wallpaper behind the entire scaffold so
/// translucent crystal cards & optical `LiquidGlass` lenses refract vivid,
/// fluid depth (Glacier Crystal in Light mode, Deep Space Glass in Dark mode).
class AmbientAuroraBackdrop extends StatefulWidget {
  const AmbientAuroraBackdrop({
    super.key,
    required this.lightOrbs,
    required this.darkOrbs,
  });

  final List<Color> lightOrbs;
  final List<Color> darkOrbs;

  @override
  State<AmbientAuroraBackdrop> createState() => _AmbientAuroraBackdropState();
}

class _AmbientAuroraBackdropState extends State<AmbientAuroraBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final orbs = dark ? widget.darkOrbs : widget.lightOrbs;
    final c0 = orbs.isNotEmpty ? orbs[0] : cs.primary;
    final c1 = orbs.length > 1 ? orbs[1] : cs.secondary;
    final c2 = orbs.length > 2 ? orbs[2] : cs.tertiary;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = Curves.easeInOutSine.transform(_ctrl.value);
          final wave = math.sin(t * math.pi);
          return Stack(
            fit: StackFit.expand,
            children: [
              // Top-left primary crystal orb
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.88 + 0.42 * t, -0.95 + 0.16 * wave),
                    radius: 1.25,
                    colors: [
                      c0.withValues(alpha: dark ? 0.28 : 0.24),
                      c0.withValues(alpha: dark ? 0.08 : 0.06),
                      c0.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.52, 1.0],
                  ),
                ),
              ),
              // Mid-right secondary liquid orb
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.95 - 0.35 * t, -0.15 + 0.28 * t),
                    radius: 1.15,
                    colors: [
                      c1.withValues(alpha: dark ? 0.22 : 0.19),
                      c1.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              // Bottom-left tertiary refraction orb (glows right under NavigationDock!)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.55 + 0.45 * wave, 0.92 - 0.14 * t),
                    radius: 1.08,
                    colors: [
                      c2.withValues(alpha: dark ? 0.24 : 0.20),
                      c2.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Expressive spring entrance animation for cards & sections.
class AnimatedEntrance extends StatefulWidget {
  const AnimatedEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offsetY = 16,
  });

  final Widget child;
  final Duration delay;
  final double offsetY;

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _curved = CurvedAnimation(
    parent: _ctrl,
    curve: SpringCurve(dropletSpring, seconds: 0.45),
  );

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        final t = _curved.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.offsetY * (1 - _curved.value)),
            child: Transform.scale(
              scale: 0.975 + 0.025 * t,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Smooth vertical rolling transition for week numerals & live counters.
class AnimatedCounterText extends StatelessWidget {
  const AnimatedCounterText({
    super.key,
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final slide = Tween<Offset>(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: Text(
        text,
        key: ValueKey(text),
        style: style,
      ),
    );
  }
}

/// Sculptural circular progress ring with glowing sweep head (`recent.design`
/// hero telemetry craft).
class CourseProgressRing extends StatelessWidget {
  const CourseProgressRing({
    super.key,
    required this.progress,
    required this.color,
    required this.centerLabel,
    this.centerSublabel,
    this.size = 76,
  });

  final double progress;
  final Color color;
  final String centerLabel;
  final String? centerSublabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final trackColor = cs.onSurface.withValues(alpha: 0.09);
    final hasSub = centerSublabel != null && centerSublabel!.isNotEmpty;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ProgressRingPainter(
              progress: value,
              color: color,
              trackColor: trackColor,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerLabel,
                    style: AppTextStyle.callout
                        .of(context, emphasized: true)
                        .copyWith(
                          color: cs.onSurface,
                          height: 1.05,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  if (hasSub) ...[
                    const SizedBox(height: 1),
                    Text(
                      centerSublabel!,
                      style: AppTextStyle.caption2
                          .of(context)
                          .copyWith(
                            fontSize: 9.5,
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  _ProgressRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 6.2;
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;
    final sweep = 2 * math.pi * progress.clamp(0.03, 1.0);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 4
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, glowPaint);

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [color.withValues(alpha: 0.65), color, color],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor;
}

class LiveCourseProgressBar extends StatelessWidget {
  const LiveCourseProgressBar({
    super.key,
    required this.progress,
    required this.color,
    this.height = 6,
  });

  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final p = progress.clamp(0.04, 1.0);
    return ClipRSuperellipse(
      borderRadius: AppRadius.full,
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: cs.onSurface.withValues(alpha: 0.09)),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: p),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: math.max(0.04, value),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height),
                      gradient: LinearGradient(
                        colors: [
                          color.withValues(alpha: 0.72),
                          color,
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Bespoke OpenWakeUp Interactive Course-Tile Refraction Lab:
/// drag the optical liquid-glass lens across crisp miniature timetable blocks
/// to test real-time refraction & chromatic dispersion with clean legibility.
class GlassPreviewStrip extends StatefulWidget {
  const GlassPreviewStrip({super.key});

  @override
  State<GlassPreviewStrip> createState() => _GlassPreviewStripState();
}

class _GlassPreviewStripState extends State<GlassPreviewStrip> {
  double _alignX = 0.0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final glassOn = LiquidGlassScope.of(context);
    final quality = LiquidGlassScope.qualityOf(context);
    final label = !glassOn
        ? '纯色平面'
        : quality == LiquidGlassQuality.ultra
        ? '极光折射'
        : '标准折射';

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            HapticFeedback.selectionClick();
            setState(() => _dragging = true);
          },
          onHorizontalDragUpdate: (d) {
            final next = ((d.localPosition.dx / w) * 2 - 1).clamp(-0.78, 0.78);
            setState(() => _alignX = next);
          },
          onHorizontalDragEnd: (_) => setState(() => _dragging = false),
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          child: ClipRSuperellipse(
            borderRadius: AppRadius.all(18),
            child: SizedBox(
              height: 68,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          cs.primary,
                          Color.lerp(cs.primary, cs.tertiary, 0.55)!,
                          cs.secondary,
                        ],
                      ),
                    ),
                  ),
                  // Crisp miniature timetable mosaic behind the draggable lens
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        for (final chip in const [
                          ('高数', '08:00'),
                          ('算法', '14:00'),
                          ('物实', '19:00'),
                          ('英语', '10:00'),
                        ])
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 5,
                              ),
                              decoration: ShapeDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: AppRadius.all(12),
                                  side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    width: 0.7,
                                  ),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    chip.$1,
                                    style: AppTextStyle.caption1
                                        .of(context, emphasized: true)
                                        .copyWith(color: Colors.white),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    chip.$2,
                                    style: AppTextStyle.caption2
                                        .of(context)
                                        .copyWith(
                                          fontSize: 9.5,
                                          color: Colors.white.withValues(
                                            alpha: 0.80,
                                          ),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  AnimatedAlign(
                    alignment: Alignment(_alignX, 0),
                    duration: _dragging
                        ? Duration.zero
                        : const Duration(milliseconds: 380),
                    curve: Curves.easeOutBack,
                    child: AnimatedScale(
                      scale: _dragging ? 1.09 : 1.0,
                      duration: const Duration(milliseconds: 160),
                      child: SizedBox(
                        width: 116,
                        height: 44,
                        child: glassOn
                            ? LiquidGlass(
                                style: _dragging
                                    ? LiquidGlassStyle.lens(cs)
                                    : LiquidGlassStyle.regular(cs),
                                borderRadius: AppRadius.full,
                                shadows: menuShadows(cs, 0.55),
                                child: Center(
                                  child: Text(
                                    label,
                                    style: AppTextStyle.caption1
                                        .of(context, emphasized: true)
                                        .copyWith(color: cs.onSurface),
                                  ),
                                ),
                              )
                            : DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: SurfaceLevel.floatingOf(cs).colorOf(cs),
                                  shape: AppShape.full,
                                ),
                                child: Center(
                                  child: Text(
                                    label,
                                    style: AppTextStyle.caption1
                                        .of(context, emphasized: true)
                                        .copyWith(color: cs.onSurface),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
    this.canDecrement = true,
    this.canIncrement = true,
  });

  final String label;
  final String valueText;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final bool canDecrement;
  final bool canIncrement;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: cs.onSurface),
            ),
          ),
          SmallActionButton(
            glyph: Glyphs.chevronBack,
            onPressed: canDecrement ? onDecrement : null,
          ),
          SizedBox(
            width: 72,
            child: Text(
              valueText,
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(
                    color: cs.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ),
          SmallActionButton(
            glyph: Glyphs.chevronForward,
            onPressed: canIncrement ? onIncrement : null,
          ),
        ],
      ),
    );
  }
}
