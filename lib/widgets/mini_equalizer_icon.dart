import 'dart:math' as math;
import 'package:flutter/material.dart';

class MiniEqualizerIcon extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final double size;

  const MiniEqualizerIcon({
    super.key,
    required this.isPlaying,
    this.color = Colors.white,
    this.size = 14,
  });

  @override
  State<MiniEqualizerIcon> createState() => _MiniEqualizerIconState();
}

class _MiniEqualizerIconState extends State<MiniEqualizerIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    if (widget.isPlaying) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(MiniEqualizerIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.repeat(reverse: true);
      } else {
        _controller.animateTo(0.2, duration: const Duration(milliseconds: 200));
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
    if (!widget.isPlaying) {
      return Icon(Icons.play_arrow_rounded, size: widget.size + 4, color: widget.color);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final val = _controller.value;
        final h1 = (0.3 + 0.7 * math.sin(val * math.pi)).clamp(0.2, 1.0) * widget.size;
        final h2 = (0.3 + 0.7 * math.sin((val + 0.3) * math.pi)).clamp(0.2, 1.0) * widget.size;
        final h3 = (0.3 + 0.7 * math.sin((val + 0.6) * math.pi)).clamp(0.2, 1.0) * widget.size;

        return SizedBox(
          width: widget.size + 4,
          height: widget.size,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _buildBar(h1),
              _buildBar(h2),
              _buildBar(h3),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBar(double height) {
    return Container(
      width: 2.5,
      height: height,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(1.5),
      ),
    );
  }
}
