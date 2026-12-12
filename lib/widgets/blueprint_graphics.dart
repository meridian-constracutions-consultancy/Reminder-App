import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/meridian_theme.dart';

/// Soft-core ambient silk gradient backdrop with subtle warm champagne & mist
/// light orbs—keeps the entire app serene, bright, and stylish across screens.
class BlueprintBackdrop extends StatelessWidget {
  final Widget child;
  const BlueprintBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _SoftSilkAmbientPainter(),
          ),
        ),
        child,
      ],
    );
  }
}

class _SoftSilkAmbientPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFAF9F5),
          MeridianColors.paperCanvas,
          Color(0xFFEEF2F9),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Top-right warm champagne glow
    final topRightCenter = Offset(size.width * 0.88, size.height * 0.12);
    final topRightRadius = math.max(size.width, size.height) * 0.42;
    canvas.drawCircle(
      topRightCenter,
      topRightRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            MeridianColors.brassLight.withOpacity(0.11),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: topRightCenter, radius: topRightRadius),
        ),
    );

    // Bottom-left cool sky mist glow
    final bottomLeftCenter = Offset(size.width * 0.12, size.height * 0.86);
    final bottomLeftRadius = math.max(size.width, size.height) * 0.38;
    canvas.drawCircle(
      bottomLeftCenter,
      bottomLeftRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            MeridianColors.cyanBlueprint.withOpacity(0.07),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: bottomLeftCenter, radius: bottomLeftRadius),
        ),
    );

    // Ultra-subtle architectural dots for classy texture without sharp grid noise
    final dotPaint = Paint()
      ..color = MeridianColors.borderAccent.withOpacity(0.24);
    const step = 48.0;
    for (double x = 24; x < size.width; x += step) {
      for (double y = 24; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Smooth soft-core entrance slide, subtle scale, and fade animation.
class AnimatedReveal extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;

  const AnimatedReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 380),
  });

  @override
  Widget build(BuildContext context) {
    final delayFactor = (index.clamp(0, 8)) * 0.04;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(
        milliseconds: (duration.inMilliseconds * (1 + delayFactor)).round(),
      ),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        final scale = 0.985 + (0.015 * value);
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 14),
            child: Transform.scale(
              scale: scale,
              child: childWidget,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Soft-core frosted glass card with gentle ambient elevation.
class SoftGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final double borderRadius;
  final Gradient? gradient;

  const SoftGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderColor,
    this.borderRadius = 22,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? MeridianColors.frostedWhite : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? MeridianColors.borderSubtle.withOpacity(0.9),
        ),
        boxShadow: [
          BoxShadow(
            color: MeridianColors.navyDeep.withOpacity(0.045),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.white.withOpacity(0.65),
            blurRadius: 2,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Interactive hover/tap card with smooth lift, scale, and pastel glow.
class SoftHoverCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color accent;
  final Color? backgroundColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const SoftHoverCard({
    super.key,
    required this.child,
    this.onTap,
    this.accent = MeridianColors.brass,
    this.backgroundColor,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 18,
  });

  @override
  State<SoftHoverCard> createState() => _SoftHoverCardState();
}

class _SoftHoverCardState extends State<SoftHoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor:
          widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -2.5 : 0, 0),
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? MeridianColors.cardWhite,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: _hovered
                ? widget.accent.withOpacity(0.55)
                : MeridianColors.borderSubtle,
          ),
          boxShadow: [
            BoxShadow(
              color: (_hovered ? widget.accent : MeridianColors.navyDeep)
                  .withOpacity(_hovered ? 0.10 : 0.04),
              blurRadius: _hovered ? 22 : 10,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: Padding(
              padding: widget.padding,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Responsive centered container ensuring safe-area padding around device
/// notches, rounded display corners, tablets, laptops, desktops, and TVs.
class ResponsiveCanvas extends StatelessWidget {
  final List<Widget> children;

  const ResponsiveCanvas({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: true,
      left: true,
      right: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final maxW = MeridianBreakpoints.maxContentWidth(w);
          final pad = MeridianBreakpoints.screenPadding(w);

          return ListView(
            padding: pad,
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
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

/// Bespoke Meridian Reminder Bell vector mark matching the app favicon.
class MeridianLogoMark extends StatelessWidget {
  final double size;
  const MeridianLogoMark({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MeridianBellLogoPainter()),
    );
  }
}

class _MeridianBellLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.04, s * 0.04, s * 0.92, s * 0.92),
      Radius.circular(s * 0.24),
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [MeridianColors.navyDeep, MeridianColors.navyMid],
        ).createShader(Rect.fromLTWH(0, 0, s, s)),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = MeridianColors.brassLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.04,
    );

    final cx = s * 0.5;
    final cy = s * 0.52;

    // Bell dome + flare
    final bell = Path()
      ..moveTo(cx - s * 0.21, cy + s * 0.14)
      ..quadraticBezierTo(cx - s * 0.19, cy - s * 0.16, cx, cy - s * 0.18)
      ..quadraticBezierTo(
          cx + s * 0.19, cy - s * 0.16, cx + s * 0.21, cy + s * 0.14)
      ..lineTo(cx + s * 0.25, cy + s * 0.19)
      ..lineTo(cx - s * 0.25, cy + s * 0.19)
      ..close();
    canvas.drawPath(bell, Paint()..color = const Color(0xFFFAF8F3));

    // Brass clapper
    canvas.drawCircle(
      Offset(cx, cy + s * 0.23),
      s * 0.055,
      Paint()..color = MeridianColors.brassLight,
    );

    // Coral reminder alert dot top-right
    canvas.drawCircle(
      Offset(cx + s * 0.19, cy - s * 0.17),
      s * 0.09,
      Paint()..color = const Color(0xFFFAF8F3),
    );
    canvas.drawCircle(
      Offset(cx + s * 0.19, cy - s * 0.17),
      s * 0.062,
      Paint()..color = MeridianColors.crimsonAlert,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom animated radial countdown gauge for a reminder deadline.
class DeadlineGauge extends StatelessWidget {
  final int daysRemaining;
  final bool isCompleted;
  final double size;

  const DeadlineGauge({
    super.key,
    required this.daysRemaining,
    required this.isCompleted,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    final Color ringColor;
    final String label;
    final double targetProgress;

    if (isCompleted) {
      ringColor = MeridianColors.emeraldOk;
      label = 'DONE';
      targetProgress = 1.0;
    } else if (daysRemaining < 0) {
      ringColor = MeridianColors.crimsonAlert;
      label = 'LATE';
      targetProgress = 1.0;
    } else if (daysRemaining == 0) {
      ringColor = MeridianColors.crimsonAlert;
      label = 'TODAY';
      targetProgress = 0.96;
    } else if (daysRemaining == 1) {
      ringColor = MeridianColors.amberTomorrow;
      label = '1D';
      targetProgress = 0.88;
    } else {
      ringColor = daysRemaining <= 3
          ? MeridianColors.amberTomorrow
          : (daysRemaining <= 7
              ? MeridianColors.brass
              : MeridianColors.cyanBlueprint);
      label = 'D-$daysRemaining';
      targetProgress =
          (1.0 - (daysRemaining.clamp(0, 30) / 30.0)).clamp(0.14, 0.92);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: targetProgress),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DeadlineGaugePainter(
              progress: progress,
              color: ringColor,
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: label.length > 4 ? 10 : 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: ringColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DeadlineGaugePainter extends CustomPainter {
  final double progress;
  final Color color;

  _DeadlineGaugePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4;
    const startAngle = -math.pi / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = MeridianColors.borderSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi * 2 * progress,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4.0,
    );
  }

  @override
  bool shouldRepaint(covariant _DeadlineGaugePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Soft-core rounded empty state illustration.
class DraftingEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;

  const DraftingEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedReveal(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SoftGlassCard(
            padding: const EdgeInsets.all(28),
            borderRadius: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CustomPaint(painter: _SoftReminderEmptyPainter()),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (action != null) ...[
                  const SizedBox(height: 20),
                  action!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SoftReminderEmptyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawCircle(
      Offset(w * 0.5, h * 0.5),
      w * 0.44,
      Paint()..color = MeridianColors.brassSoftBg,
    );
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.5),
      w * 0.34,
      Paint()..color = MeridianColors.cardWhite,
    );

    final bell = Path()
      ..moveTo(w * 0.34, h * 0.61)
      ..quadraticBezierTo(w * 0.36, h * 0.34, w * 0.5, h * 0.33)
      ..quadraticBezierTo(w * 0.64, h * 0.34, w * 0.66, h * 0.61)
      ..lineTo(w * 0.69, h * 0.65)
      ..lineTo(w * 0.31, h * 0.65)
      ..close();
    canvas.drawPath(bell, Paint()..color = MeridianColors.navyDeep);

    canvas.drawCircle(
      Offset(w * 0.5, h * 0.70),
      w * 0.045,
      Paint()..color = MeridianColors.brassLight,
    );
    canvas.drawCircle(
      Offset(w * 0.66, h * 0.35),
      w * 0.065,
      Paint()..color = MeridianColors.crimsonAlert,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
