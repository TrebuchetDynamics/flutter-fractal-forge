import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Animated loading indicator with fractal-inspired design.
class FractalLoadingIndicator extends StatefulWidget {
  final double size;
  final Color? color;
  final String? message;

  const FractalLoadingIndicator({
    Key? key,
    this.size = 64,
    this.color,
    this.message,
  }) : super(key: key);

  @override
  State<FractalLoadingIndicator> createState() =>
      _FractalLoadingIndicatorState();
}

class _FractalLoadingIndicatorState extends State<FractalLoadingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _pulseController;
  late AnimationController _morphController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    )..repeat();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _morphController = AnimationController(
      duration: const Duration(milliseconds: 4000),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _pulseController.dispose();
    _morphController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: const CircularProgressIndicator(strokeWidth: 2),
      );
    }
    final color = widget.color ?? AppColors.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _rotationController,
              _pulseController,
              _morphController,
            ]),
            builder: (context, child) {
              return CustomPaint(
                painter: _FractalLoadingPainter(
                  rotation: _rotationController.value,
                  pulse: _pulseController.value,
                  morph: _morphController.value,
                  color: color,
                ),
              );
            },
          ),
        ),
        if (widget.message != null) ...[
          const SizedBox(height: AppSpacing.lg),
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              return Opacity(
                opacity: 0.6 + _pulseController.value * 0.4,
                child: Text(
                  widget.message!,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _FractalLoadingPainter extends CustomPainter {
  final double rotation;
  final double pulse;
  final double morph;
  final Color color;

  _FractalLoadingPainter({
    required this.rotation,
    required this.pulse,
    required this.morph,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width / 3;

    // Draw multiple rotating spirals
    for (var layer = 0; layer < 3; layer++) {
      final layerOpacity = 1.0 - layer * 0.25;
      final layerRotation = rotation * math.pi * 2 + layer * math.pi / 3;
      final layerRadius = baseRadius * (1 + pulse * 0.15) * (1 - layer * 0.15);

      final paint = Paint()
        ..color = color.withValues(alpha: layerOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 - layer * 0.5
        ..strokeCap = StrokeCap.round;

      // Draw spiral arm
      final path = Path();
      const points = 60;
      for (var i = 0; i < points; i++) {
        final t = i / points;
        final angle = layerRotation + t * math.pi * 2 * 1.5;
        final r = layerRadius *
            t *
            (1 + math.sin(morph * math.pi * 2 + t * math.pi * 4) * 0.1);
        final point = center + Offset(math.cos(angle) * r, math.sin(angle) * r);

        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path, paint);
    }

    // Draw pulsing center
    final centerPaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 4 + pulse * 2, centerPaint);

    // Draw orbiting dots
    for (var i = 0; i < 5; i++) {
      final angle = rotation * math.pi * 2 * 2 + i * math.pi * 2 / 5;
      final orbitRadius = baseRadius * 0.6;
      final dotPos = center +
          Offset(
            math.cos(angle) * orbitRadius,
            math.sin(angle) * orbitRadius,
          );
      final dotSize = 3 + math.sin(morph * math.pi * 2 + i) * 1.5;

      canvas.drawCircle(
        dotPos,
        dotSize,
        Paint()..color = color.withValues(alpha: 0.6),
      );
    }
  }

  @override
  bool shouldRepaint(_FractalLoadingPainter oldDelegate) => true;
}

/// Smooth morphing transition between fractal types.
class FractalMorphTransition extends StatefulWidget {
  final String currentFractalType;
  final Widget child;
  final Duration duration;

  const FractalMorphTransition({
    Key? key,
    required this.currentFractalType,
    required this.child,
    this.duration = const Duration(milliseconds: 600),
  }) : super(key: key);

  @override
  State<FractalMorphTransition> createState() => _FractalMorphTransitionState();
}

class _FractalMorphTransitionState extends State<FractalMorphTransition>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _morphAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    );

    _morphAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.6, curve: Curves.easeInOut),
    );

    _glowAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void didUpdateWidget(FractalMorphTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentFractalType != oldWidget.currentFractalType) {
      HapticFeedback.lightImpact();
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final morphValue = _morphAnimation.value;
        final glowValue = _glowAnimation.value;

        return Stack(
          children: [
            // Apply morph effect without scaling the canvas; route/module
            // transitions must not look like an unintended camera zoom.
            Transform.scale(
              scale: 1.0,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(morphValue * math.pi * 0.1),
                child: Opacity(
                  opacity: 1.0 - morphValue * 0.3,
                  child: widget.child,
                ),
              ),
            ),

            // Glow overlay during transition
            if (glowValue > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: glowValue * 0.3),
                          AppColors.secondary
                              .withValues(alpha: glowValue * 0.15),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ),
              ),

            // Ripple effect
            if (glowValue > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MorphRipplePainter(
                      progress: _controller.value,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MorphRipplePainter extends CustomPainter {
  final double progress;
  final Color color;

  _MorphRipplePainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.max(size.width, size.height);

    // Draw multiple expanding rings
    for (var i = 0; i < 3; i++) {
      final ringProgress = (progress - i * 0.15).clamp(0.0, 1.0);
      if (ringProgress <= 0) continue;

      final radius = maxRadius * ringProgress;
      final opacity = (1 - ringProgress) * 0.5;

      final paint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_MorphRipplePainter oldDelegate) =>
      progress != oldDelegate.progress;
}

/// Breathing animation wrapper for subtle ambient effects.
class BreathingAnimation extends StatefulWidget {
  final Widget child;
  final double minScale;
  final double maxScale;
  final Duration duration;

  const BreathingAnimation({
    Key? key,
    required this.child,
    this.minScale = 0.98,
    this.maxScale = 1.02,
    this.duration = const Duration(milliseconds: 3000),
  }) : super(key: key);

  @override
  State<BreathingAnimation> createState() => _BreathingAnimationState();
}

class _BreathingAnimationState extends State<BreathingAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(
      begin: widget.minScale,
      end: widget.maxScale,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: widget.child,
        );
      },
    );
  }
}
