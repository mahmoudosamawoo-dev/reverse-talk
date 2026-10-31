import 'dart:async';
import 'package:flutter/material.dart';
import '../services/audio_manager.dart';

class TimeBombIndicator extends StatefulWidget {
  final int totalSeconds;
  final VoidCallback onTimeOut;
  final bool isRecording;

  const TimeBombIndicator({
    super.key,
    this.totalSeconds = 8,
    required this.onTimeOut,
    required this.isRecording,
  });

  @override
  State<TimeBombIndicator> createState() => _TimeBombIndicatorState();
}

class _TimeBombIndicatorState extends State<TimeBombIndicator>
    with SingleTickerProviderStateMixin {
  final AudioManager _audio = AudioManager();
  late int _remaining;
  Timer? _timer;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _remaining = widget.totalSeconds;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);

    if (widget.isRecording) {
      _startCountdown();
    }
  }

  @override
  void didUpdateWidget(covariant TimeBombIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRecording && !oldWidget.isRecording) {
      _remaining = widget.totalSeconds;
      _startCountdown();
    } else if (!widget.isRecording && oldWidget.isRecording) {
      _stopCountdown();
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) return;
      if (_remaining > 1) {
        setState(() => _remaining--);
        // Play ticking sound
        await _audio.playTick();
      } else {
        _timer?.cancel();
        _timer = null;
        setState(() => _remaining = 0);
        await _audio.playExplosion();
        widget.onTimeOut();
      }
    });
  }

  void _stopCountdown() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopCountdown();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _remaining / widget.totalSeconds;
    final isCritical = _remaining <= 3;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isCritical ? const Color(0xFFFF4B4B) : const Color(0xFFFFC800),
          width: 2.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (isCritical ? const Color(0xFFFF4B4B) : const Color(0xFFFFC800))
                .withValues(alpha: 0.15),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: isCritical ? 1.0 + _pulseController.value * 0.25 : 1.0,
                        child: Text(
                          isCritical ? '💥' : '💣',
                          style: const TextStyle(fontSize: 22),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isRecording ? 'قنبلة الوقت شغالة!' : 'وضع قنبلة الوقت مفعل 💣',
                    style: TextStyle(
                      color: isCritical ? const Color(0xFFD62929) : const Color(0xFFB87800),
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isCritical ? const Color(0xFFFF4B4B) : const Color(0xFFFFC800),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '00:0$_remaining ثانية',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFEFECE4),
              valueColor: AlwaysStoppedAnimation<Color>(
                isCritical ? const Color(0xFFFF4B4B) : const Color(0xFFFFC800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
