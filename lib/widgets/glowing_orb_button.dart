import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class GlowingOrbButton extends StatefulWidget {
  final bool isRecording;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final String readyLabel;
  final String recordingLabel;

  const GlowingOrbButton({
    super.key,
    required this.isRecording,
    required this.onStart,
    required this.onStop,
    this.readyLabel = 'اضغط للتسجيل',
    this.recordingLabel = 'اضغط للإيقاف وعكس الصوت',
  });

  @override
  State<GlowingOrbButton> createState() => _GlowingOrbButtonState();
}

class _GlowingOrbButtonState extends State<GlowingOrbButton>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _rippleController;
  Timer? _recordTimer;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    if (widget.isRecording) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(covariant GlowingOrbButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRecording && !oldWidget.isRecording) {
      _startTimer();
    } else if (!widget.isRecording && oldWidget.isRecording) {
      _stopTimer();
    }
  }

  void _startTimer() {
    _seconds = 0;
    _rippleController.repeat();
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => _seconds++);
    });
  }

  void _stopTimer() {
    _rippleController.stop();
    _recordTimer?.cancel();
    _recordTimer = null;
    _seconds = 0;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rippleController.dispose();
    _recordTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.heavyImpact();
    if (widget.isRecording) {
      widget.onStop();
    } else {
      widget.onStart();
    }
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
        GestureDetector(
          onTap: _handleTap,
          child: SizedBox(
            width: 140,
            height: 140,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer Breathing Ripple (when recording)
                if (isRec)
                  AnimatedBuilder(
                    animation: _rippleController,
                    builder: (context, child) {
                      final val = _rippleController.value;
                      return Container(
                        width: 100 + (val * 40),
                        height: 100 + (val * 40),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.crimson.withValues(alpha: (1.0 - val) * 0.6),
                            width: 2.5,
                          ),
                        ),
                      );
                    },
                  ),

                // Soft Outer Glow Ring
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final scale = 1.0 + (_pulseController.value * 0.1);
                    return Container(
                      width: 108 * scale,
                      height: 108 * scale,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (isRec ? AppColors.coral : AppColors.primary)
                                .withValues(alpha: isRec ? 0.35 : 0.25),
                            blurRadius: isRec ? 30 : 20,
                            spreadRadius: isRec ? 6 : 2,
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // Main 3D Tactile Orb Core
                Container(
                  width: 94,
                  height: 94,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isRec
                          ? [AppColors.coral, AppColors.coralDark]
                          : [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.4),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isRec ? AppColors.coralDark : AppColors.primaryDark)
                            .withValues(alpha: 0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: isRec
                          ? Container(
                              key: const ValueKey('stop_icon'),
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x202B2D38), blurRadius: 6),
                                ],
                              ),
                            )
                          : const Icon(
                              Icons.mic_rounded,
                              key: ValueKey('mic_icon'),
                              color: Colors.white,
                              size: 46,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Indicator Pill (Playful Clay Style)
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: isRec
                ? AppColors.coral.withValues(alpha: 0.12)
                : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isRec
                  ? AppColors.coral.withValues(alpha: 0.4)
                  : AppColors.borderClay,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isRec) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.coral,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'تسجيل... ${_formatTimer(_seconds)}',
                  style: const TextStyle(
                    color: AppColors.coralDark,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ] else
                Text(
                  widget.readyLabel,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
