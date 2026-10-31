import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/audio_manager.dart';
import '../theme/app_theme.dart';

/// Clean on-screen 3-2-1 countdown overlay.
/// Animates 3 -> 2 -> 1 directly on the screen with blur and ticks,
/// then immediately starts recording without any interstitial or "سجّل" prompt.
class ReadyCountdownOverlay extends StatefulWidget {
  final VoidCallback onCountdownComplete;
  final VoidCallback onCancel;
  final String? title;

  const ReadyCountdownOverlay({
    super.key,
    required this.onCountdownComplete,
    required this.onCancel,
    this.title,
  });

  @override
  State<ReadyCountdownOverlay> createState() => _ReadyCountdownOverlayState();
}

class _ReadyCountdownOverlayState extends State<ReadyCountdownOverlay>
    with SingleTickerProviderStateMixin {
  int _count = 3;
  Timer? _timer;
  late final AnimationController _animController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  final AudioManager _audio = AudioManager();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _scaleAnimation = Tween<double>(begin: 0.4, end: 1.1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );

    _triggerTick(3);
    _startTimer();
  }

  void _triggerTick(int count) {
    HapticFeedback.heavyImpact();
    _audio.playTick();
    _animController.forward(from: 0.0);
  }

  void _startTimer() {
    // 650ms per tick: 3 -> 2 -> 1 -> immediately starts recording!
    _timer = Timer.periodic(const Duration(milliseconds: 650), (timer) {
      if (!mounted) return;
      if (_count > 1) {
        setState(() => _count--);
        _triggerTick(_count);
      } else {
        // Count was 1, time is up -> finish immediately!
        timer.cancel();
        HapticFeedback.heavyImpact();
        _audio.playChime();
        widget.onCountdownComplete();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onCancel,
      behavior: HitTestBehavior.opaque,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          color: Colors.black.withAlpha(190),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.title != null && widget.title!.isNotEmpty) ...[
                Text(
                  widget.title!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Clean solid white circle with large crisp number
              AnimatedBuilder(
                animation: _animController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Opacity(
                      opacity: _fadeAnimation.value.clamp(0.0, 1.0),
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x66000000),
                              blurRadius: 32,
                              spreadRadius: 4,
                              offset: Offset(0, 10),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$_count',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 74,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'المس للإلغاء',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
