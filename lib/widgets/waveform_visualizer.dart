import 'dart:math';
import 'package:flutter/material.dart';

class WaveformVisualizer extends StatefulWidget {
  final bool isRecording;
  final bool isPlaying;
  final double? currentAmplitude; // -160 to 0 dB
  final Color primaryColor;
  final Color secondaryColor;
  final int barCount;
  final double height;

  const WaveformVisualizer({
    super.key,
    required this.isRecording,
    required this.isPlaying,
    this.currentAmplitude,
    this.primaryColor = const Color(0xFF8B5CF6),
    this.secondaryColor = const Color(0xFF06B6D4),
    this.barCount = 28,
    this.height = 70.0,
  });

  @override
  State<WaveformVisualizer> createState() => _WaveformVisualizerState();
}

class _WaveformVisualizerState extends State<WaveformVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  final Random _random = Random();
  late List<double> _barHeights;

  @override
  void initState() {
    super.initState();
    _barHeights = List.generate(widget.barCount, (i) => 0.15 + _random.nextDouble() * 0.2);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    )..addListener(() {
        if (widget.isRecording || widget.isPlaying) {
          setState(() {
            double ampMultiplier = 0.5;
            if (widget.currentAmplitude != null) {
              // Map dB (-60 to 0) to (0.1 to 1.0)
              final norm = ((widget.currentAmplitude! + 60) / 60).clamp(0.1, 1.0);
              ampMultiplier = norm;
            }

            for (int i = 0; i < widget.barCount; i++) {
              final target = 0.15 + (_random.nextDouble() * 0.85 * ampMultiplier);
              _barHeights[i] = _barHeights[i] * 0.4 + target * 0.6;
            }
          });
        }
      });

    _animController.repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.isRecording || widget.isPlaying;

    return Container(
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(widget.barCount, (index) {
          final barH = active ? (_barHeights[index] * widget.height) : 6.0;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 2.2),
            width: 4,
            height: max(barH, 4.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: active
                    ? [
                        widget.primaryColor,
                        widget.secondaryColor,
                      ]
                    : [
                        const Color(0xFFD6D1C4),
                        const Color(0xFFE8E4DA),
                      ],
              ),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: widget.primaryColor.withValues(alpha: 0.35),
                        blurRadius: 6,
                        spreadRadius: 1,
                      )
                    ]
                  : null,
            ),
          );
        }),
      ),
    );
  }
}
