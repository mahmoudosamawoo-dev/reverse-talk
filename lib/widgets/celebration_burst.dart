import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CelebrationParticle {
  final double angle;
  final double speed;
  final double size;
  final String emoji;
  final double rotationSpeed;

  CelebrationParticle({
    required this.angle,
    required this.speed,
    required this.size,
    required this.emoji,
    required this.rotationSpeed,
  });
}

class InteractiveCelebrationPill extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final List<String> emojis;
  final int particleCount;

  const InteractiveCelebrationPill({
    super.key,
    required this.child,
    this.onTap,
    this.emojis = const ['⭐', '⚡', '✨', '🔥', '🎉'],
    this.particleCount = 10,
  });

  @override
  State<InteractiveCelebrationPill> createState() => _InteractiveCelebrationPillState();
}

class _InteractiveCelebrationPillState extends State<InteractiveCelebrationPill>
    with TickerProviderStateMixin {
  late AnimationController _bounceController;
  late Animation<double> _scaleAnimation;

  late AnimationController _burstController;
  final List<CelebrationParticle> _particles = [];
  final Random _rand = Random();

  @override
  void initState() {
    super.initState();
    // Bouncy scale controller
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.88).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.88, end: 1.12).chain(CurveTween(curve: Curves.easeOutBack)), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.12, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 25),
    ]).animate(_bounceController);

    // Particle burst controller
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
  }

  void _triggerBurst() {
    HapticFeedback.mediumImpact();

    _particles.clear();
    for (int i = 0; i < widget.particleCount; i++) {
      final angle = (i * (2 * pi / widget.particleCount)) + (_rand.nextDouble() * 0.4 - 0.2);
      final speed = 35.0 + _rand.nextDouble() * 45.0;
      final size = 13.0 + _rand.nextDouble() * 7.0;
      final emoji = widget.emojis[_rand.nextInt(widget.emojis.length)];
      final rot = (_rand.nextDouble() - 0.5) * 3.5;

      _particles.add(
        CelebrationParticle(
          angle: angle,
          speed: speed,
          size: size,
          emoji: emoji,
          rotationSpeed: rot,
        ),
      );
    }

    _bounceController.forward(from: 0.0);
    _burstController.forward(from: 0.0);

    widget.onTap?.call();
  }

  @override
  void dispose() {
    _bounceController.dispose();
    _burstController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _triggerBurst,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          ScaleTransition(
            scale: _scaleAnimation,
            child: widget.child,
          ),
          // Particle burst overlay
          AnimatedBuilder(
            animation: _burstController,
            builder: (context, child) {
              if (!_burstController.isAnimating) {
                return const SizedBox.shrink();
              }
              final t = _burstController.value;
              final opacity = (1.0 - t).clamp(0.0, 1.0);

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: _particles.map((p) {
                  final distance = p.speed * Curves.easeOutQuad.transform(t);
                  final dx = cos(p.angle) * distance;
                  final dy = sin(p.angle) * distance + (t * t * 18); // slight gravity pull
                  final rot = p.rotationSpeed * t * pi;

                  return Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.rotate(
                      angle: rot,
                      child: Opacity(
                        opacity: opacity,
                        child: Text(
                          p.emoji,
                          style: TextStyle(fontSize: p.size),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
