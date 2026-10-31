import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ConfettiParticle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  Color color;
  double rotation;
  double vRotation;
  bool isCircle;

  ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotation,
    required this.vRotation,
    this.isCircle = false,
  });
}

class ConfettiOverlay extends StatefulWidget {
  final Widget child;
  final bool showConfetti;

  const ConfettiOverlay({
    super.key,
    required this.child,
    required this.showConfetti,
  });

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<ConfettiParticle> _particles = [];
  final Random _rand = Random();

  final List<Color> _colors = const [
    AppColors.primary,      // Grass Green
    AppColors.secondary,    // Sky Blue
    AppColors.coral,        // Vibrant Coral
    AppColors.yellow,       // Butter Yellow
    AppColors.purple,       // Playful Lilac
    AppColors.pink,         // Bubblegum Pink
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..addListener(_updateParticles);

    if (widget.showConfetti) {
      _spawnConfetti();
    }
  }

  @override
  void didUpdateWidget(covariant ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showConfetti && !oldWidget.showConfetti) {
      _spawnConfetti();
    }
  }

  void _spawnConfetti() {
    _particles.clear();
    for (int i = 0; i < 75; i++) {
      _particles.add(
        ConfettiParticle(
          x: 0.15 + _rand.nextDouble() * 0.7,
          y: -0.1 - _rand.nextDouble() * 0.25,
          vx: (_rand.nextDouble() - 0.5) * 0.009,
          vy: 0.005 + _rand.nextDouble() * 0.013,
          size: 7 + _rand.nextDouble() * 6,
          color: _colors[_rand.nextInt(_colors.length)],
          rotation: _rand.nextDouble() * 2 * pi,
          vRotation: (_rand.nextDouble() - 0.5) * 0.22,
          isCircle: _rand.nextBool(),
        ),
      );
    }
    _controller.forward(from: 0.0);
  }

  void _updateParticles() {
    for (final p in _particles) {
      p.x += p.vx;
      p.y += p.vy;
      p.vy += 0.00028; // gravity
      p.rotation += p.vRotation;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_controller.isAnimating)
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(particles: _particles),
            ),
          ),
      ],
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<ConfettiParticle> particles;

  _ConfettiPainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final px = p.x * size.width;
      final py = p.y * size.height;

      if (py > size.height + 25) continue;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation);

      final paint = Paint()..color = p.color;
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
            const Radius.circular(2.5),
          ),
          paint,
        );
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => true;
}
