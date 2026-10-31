import 'dart:async';
import 'package:flutter/material.dart';

class RecordButton extends StatefulWidget {
  final bool isRecording;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final String readyLabel;
  final String recordingLabel;

  const RecordButton({
    super.key,
    required this.isRecording,
    required this.onStart,
    required this.onStop,
    this.readyLabel = 'اضغط للتسجيل',
    this.recordingLabel = 'اضغط للإيقاف',
  });

  @override
  State<RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<RecordButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Timer? _recordTimer;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    if (widget.isRecording) {
      _startTimerAndPulse();
    }
  }

  @override
  void didUpdateWidget(covariant RecordButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRecording && !oldWidget.isRecording) {
      _startTimerAndPulse();
    } else if (!widget.isRecording && oldWidget.isRecording) {
      _stopTimerAndPulse();
    }
  }

  void _startTimerAndPulse() {
    _seconds = 0;
    _pulseController.repeat(reverse: true);
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _seconds++);
      }
    });
  }

  void _stopTimerAndPulse() {
    _pulseController.stop();
    _pulseController.reset();
    _recordTimer?.cancel();
    _recordTimer = null;
    _seconds = 0;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _recordTimer?.cancel();
    super.dispose();
  }

  String _formatTimer(int s) {
    final m = s ~/ 60;
    final sec = s % 60;
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isRec = widget.isRecording;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Pulsing Circle
        GestureDetector(
          onTap: isRec ? widget.onStop : widget.onStart,
          child: AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  // Outer Glow / Ring when recording
                  if (isRec)
                    Container(
                      width: 96 * _pulseAnimation.value,
                      height: 96 * _pulseAnimation.value,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF43F5E).withOpacity(0.25),
                      ),
                    ),

                  // Button Body
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: isRec
                            ? [const Color(0xFFE11D48), const Color(0xFFBE123C)]
                            : [const Color(0xFF8B5CF6), const Color(0xFF6366F1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isRec ? const Color(0xFFE11D48) : const Color(0xFF8B5CF6))
                              .withOpacity(0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        isRec ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 14),

        // Timer or Prompt
        if (isRec)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFF43F5E),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'تسجيل... ${_formatTimer(_seconds)}',
                style: const TextStyle(
                  color: Color(0xFFF43F5E),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          )
        else
          Text(
            widget.readyLabel,
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
      ],
    );
  }
}
