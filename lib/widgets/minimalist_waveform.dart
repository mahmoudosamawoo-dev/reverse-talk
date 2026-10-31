import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class MinimalistWaveform extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final double height;
  final int barCount;
  final bool showLiveBadge;
  final String liveLabel;

  const MinimalistWaveform({
    super.key,
    required this.isPlaying,
    this.color = AppColors.textPrimary,
    this.height = 36,
    this.barCount = 24,
    this.showLiveBadge = false,
    this.liveLabel = 'جاري تشغيل الصوت الآن',
  });

  @override
  State<MinimalistWaveform> createState() => _MinimalistWaveformState();
}

class _MinimalistWaveformState extends State<MinimalistWaveform> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  // Normalized base bar profiles (0.3 to 1.0)
  static const List<double> _baseHeights = [
    0.35, 0.65, 0.95, 0.45, 0.80, 1.00, 0.70, 0.50, 0.85, 0.90,
    0.55, 0.80, 0.95, 0.65, 0.40, 0.85, 0.60, 0.45, 0.75, 0.35,
    0.50, 0.90, 0.70, 0.40
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.isPlaying) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(MinimalistWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.repeat(reverse: true);
      } else {
        _controller.animateTo(0.0, duration: const Duration(milliseconds: 200));
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final animValue = _controller.value;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: widget.isPlaying ? widget.color.withAlpha(12) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: List.generate(widget.barCount, (i) {
                  final base = _baseHeights[i % _baseHeights.length];
                  final phase = (i * 0.4) + (animValue * math.pi * 1.5);
                  final mod = widget.isPlaying ? (0.25 + 0.75 * ((1 + math.sin(phase)) / 2)) : 0.20;
                  final barH = (base * mod * widget.height).clamp(4.0, widget.height);

                  return Container(
                    width: 3.5,
                    height: barH,
                    margin: const EdgeInsets.symmetric(horizontal: 2.0),
                    decoration: BoxDecoration(
                      color: widget.isPlaying ? widget.color : widget.color.withAlpha(45),
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: widget.isPlaying
                          ? [
                              BoxShadow(
                                color: widget.color.withAlpha(35),
                                blurRadius: 4,
                                spreadRadius: 0.5,
                              ),
                            ]
                          : null,
                    ),
                  );
                }),
              ),
            );
          },
        ),
        if (widget.showLiveBadge && widget.isPlaying) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: widget.color.withAlpha(20),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.liveLabel,
                  style: TextStyle(
                    color: widget.color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
