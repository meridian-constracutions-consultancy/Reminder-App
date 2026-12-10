import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/meridian_theme.dart';

/// Light architectural drafting-paper backdrop with subtle coordinate lines.
class BlueprintBackdrop extends StatelessWidget {
  final Widget child;
  const BlueprintBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _LightBlueprintGridPainter(),
          ),
        ),
        child,
      ],
    );
  }
}

class _LightBlueprintGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFAF9F5),
          MeridianColors.paperCanvas,
          Color(0xFFF1F4F9),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final minorPaint = Paint()
      ..color = MeridianColors.gridLine.withOpacity(0.45)
      ..strokeWidth = 0.7;

    const minorStep = 36.0;
    for (double x = 0; x < size.width; x += minorStep) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), minorPaint);
    }
    for (double y = 0; y < size.height; y += minorStep) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), minorPaint);
    }

    final majorPaint = Paint()
      ..color = MeridianColors.borderSubtle.withOpacity(0.55)
      ..strokeWidth = 0.9;

    final crossPaint = Paint()
      ..color = MeridianColors.brass.withOpacity(0.28)
      ..strokeWidth = 1.2;

    const majorStep = 144.0;
    for (double x = 0; x < size.width; x += majorStep) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), majorPaint);
      for (double y = 0; y < size.height; y += majorStep) {
        canvas.drawLine(Offset(x - 4, y), Offset(x + 4, y), crossPaint);
        canvas.drawLine(Offset(x, y - 4), Offset(x, y + 4), crossPaint);
      }
    }
    for (double y = 0; y < size.height; y += majorStep) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), majorPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Smooth entrance slide+fade animation for cards and sections.
class AnimatedReveal extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;

  const AnimatedReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 360),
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
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 14),
            child: childWidget,
          ),
        );
      },
      child: child,
    );
  }
}

/// Bespoke Meridian Constructions architectural compass + "M" vector mark.
class MeridianLogoMark extends StatelessWidget {
  final double size;
  const MeridianLogoMark({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MeridianLogoPainter()),
    );
  }
}

class _MeridianLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width * 0.45;

    final platePath = Path();
    for (int i = 0; i < 8; i++) {
      final angle = (math.pi / 4) * i + (math.pi / 8);
      final pt = Offset(cx + r * math.cos(angle), cy + r * math.sin(angle));
      if (i == 0) {
        platePath.moveTo(pt.dx, pt.dy);
      } else {
        platePath.lineTo(pt.dx, pt.dy);
      }
    }
    platePath.close();

    canvas.drawPath(
      platePath,
      Paint()
        ..color = MeridianColors.navyDeep
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      platePath,
      Paint()
        ..color = MeridianColors.brassLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.045,
    );

    canvas.drawCircle(
      Offset(cx, cy),
      r * 0.72,
      Paint()
        ..color = Colors.white.withOpacity(0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.025,
    );

    final mPath = Path()
      ..moveTo(cx - r * 0.44, cy + r * 0.34)
      ..lineTo(cx - r * 0.22, cy - r * 0.36)
      ..lineTo(cx, cy + r * 0.08)
      ..lineTo(cx + r * 0.22, cy - r * 0.36)
      ..lineTo(cx + r * 0.44, cy + r * 0.34);

    canvas.drawPath(
      mPath,
      Paint()
        ..color = MeridianColors.brassLight
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = size.width * 0.075,
    );

    canvas.drawCircle(
      Offset(cx, cy - r * 0.46),
      size.width * 0.055,
      Paint()..color = Colors.white,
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

/// Custom vector drafting board empty state illustration.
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
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: MeridianColors.cardWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: MeridianColors.borderSubtle),
              boxShadow: [
                BoxShadow(
                  color: MeridianColors.navyDeep.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CustomPaint(painter: _DraftingIllustrationPainter()),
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

class _DraftingIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final sheetRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.12, h * 0.16, w * 0.76, h * 0.68),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      sheetRect,
      Paint()..color = MeridianColors.panelTint,
    );
    canvas.drawRRect(
      sheetRect,
      Paint()
        ..color = MeridianColors.borderAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final linePaint = Paint()
      ..color = MeridianColors.navyMid.withOpacity(0.35)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(w * 0.22, h * 0.34), Offset(w * 0.65, h * 0.34), linePaint);
    canvas.drawLine(Offset(w * 0.22, h * 0.48), Offset(w * 0.55, h * 0.48), linePaint);
    canvas.drawLine(Offset(w * 0.22, h * 0.62), Offset(w * 0.45, h * 0.62), linePaint);

    final ruler = Path()
      ..moveTo(w * 0.54, h * 0.74)
      ..lineTo(w * 0.86, h * 0.74)
      ..lineTo(w * 0.86, h * 0.42)
      ..close();
    canvas.drawPath(
      ruler,
      Paint()..color = MeridianColors.brass.withOpacity(0.22),
    );
    canvas.drawPath(
      ruler,
      Paint()
        ..color = MeridianColors.brass
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
