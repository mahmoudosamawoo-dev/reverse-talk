import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

enum CassetteMode {
  idle,       // Tape is paused
  recording,  // Tape spins forward smoothly
  reversing,  // Tape rewinds backwards fast!
  playing,    // Playing forward or backward based on isReverse
}

class RetroCassetteDeck extends StatefulWidget {
  final CassetteMode mode;
  final bool isReverse;
  final double? amplitude; // -160 to 0 dB
  final String label;
  final String subLabel;

  const RetroCassetteDeck({
    super.key,
    required this.mode,
    this.isReverse = false,
    this.amplitude,
    this.label = 'TAPE 01: كلامك العادي',
    this.subLabel = 'HI-FI STEREO 44.1kHz',
  });

  @override
  State<RetroCassetteDeck> createState() => _RetroCassetteDeckState();
}

class _RetroCassetteDeckState extends State<RetroCassetteDeck>
    with SingleTickerProviderStateMixin {
  late AnimationController _spinController;
  bool _isManualSpinning = false;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _updateAnimation();
  }

  void _triggerToyScratch() {
    if (widget.mode != CassetteMode.idle) return;
    HapticFeedback.selectionClick();
    setState(() => _isManualSpinning = true);
    _spinController.duration = const Duration(milliseconds: 650);
    _spinController.repeat(reverse: false);
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted && widget.mode == CassetteMode.idle) {
        _spinController.stop();
        setState(() => _isManualSpinning = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant RetroCassetteDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode || oldWidget.isReverse != widget.isReverse) {
      _updateAnimation();
    }
  }

  void _updateAnimation() {
    if (widget.mode == CassetteMode.idle) {
      _spinController.stop();
    } else if (widget.mode == CassetteMode.reversing) {
      // High speed reverse
      _spinController.duration = const Duration(milliseconds: 700);
      _spinController.repeat(reverse: false);
    } else if (widget.mode == CassetteMode.recording) {
      // Normal speed forward
      _spinController.duration = const Duration(milliseconds: 2200);
      _spinController.repeat(reverse: false);
    } else {
      // Playing
      _spinController.duration = const Duration(milliseconds: 2000);
      _spinController.repeat(reverse: false);
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSpinning = widget.mode != CassetteMode.idle || _isManualSpinning;
    final isRewind = widget.isReverse || widget.mode == CassetteMode.reversing;
    final accentColor = isRewind
        ? AppColors.secondary
        : (widget.mode == CassetteMode.recording ? AppColors.coral : AppColors.primary);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isSpinning ? accentColor.withValues(alpha: 0.6) : AppColors.borderClay,
          width: 2.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B2D38).withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          if (isSpinning)
            BoxShadow(
              color: accentColor.withValues(alpha: 0.15),
              blurRadius: 16,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Stack(
        children: [
          // Corner Cute Toy Rivets
          Positioned(top: 0, left: 0, child: _buildScrewRivet()),
          Positioned(top: 0, right: 0, child: _buildScrewRivet()),
          Positioned(bottom: 0, left: 0, child: _buildScrewRivet()),
          Positioned(bottom: 0, right: 0, child: _buildScrewRivet()),

          Column(
            children: [
              // Header Strip
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSpinning ? accentColor : AppColors.borderClay,
                          boxShadow: isSpinning
                              ? [
                                  BoxShadow(
                                    color: accentColor.withValues(alpha: 0.6),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.label,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isRewind
                          ? AppColors.secondary.withValues(alpha: 0.14)
                          : (widget.mode == CassetteMode.recording
                              ? AppColors.coral.withValues(alpha: 0.14)
                              : AppColors.primary.withValues(alpha: 0.14)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isRewind
                            ? AppColors.secondary.withValues(alpha: 0.3)
                            : (widget.mode == CassetteMode.recording
                                ? AppColors.coral.withValues(alpha: 0.3)
                                : AppColors.primary.withValues(alpha: 0.3)),
                      ),
                    ),
                    child: Text(
                      isRewind ? '◄◄ REVERSE' : (widget.mode == CassetteMode.recording ? '● REC' : '► PLAY'),
                      style: TextStyle(
                        color: isRewind
                            ? AppColors.secondaryDark
                            : (widget.mode == CassetteMode.recording ? AppColors.coralDark : AppColors.primaryDark),
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Cassette Tape Window & Spools (Cheerful Toy Recorder Style)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _triggerToyScratch,
                child: Container(
                  height: 94,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F8FC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2EAF4), width: 1.5),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Tape Graphic in background
                      Container(
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 62),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderClay),
                        ),
                        child: Center(
                          child: Text(
                            widget.subLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),

                      // Magnetic tape ribbon running along the bottom
                      Positioned(
                        bottom: 8,
                        left: 36,
                        right: 36,
                        child: Container(
                          height: 3.5,
                          decoration: BoxDecoration(
                            color: const Color(0xFFB39268),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Spools (Left & Right Wheels)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildSpool(isRewind ? -1 : 1, accentColor),
                          // Center Tape Head Indicator
                          _buildTapeHeadIndicator(accentColor, isSpinning),
                          _buildSpool(isRewind ? -1 : 1, accentColor),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Studio VU LED Meter
              _buildVuMeter(accentColor, isSpinning),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScrewRivet() {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFE6E2D8),
        border: Border.all(color: const Color(0xFFCCC7BC), width: 1),
      ),
      child: Center(
        child: Container(
          width: 4,
          height: 1,
          color: const Color(0xFF9E998E),
        ),
      ),
    );
  }

  Widget _buildSpool(int direction, Color accentColor) {
    return AnimatedBuilder(
      animation: _spinController,
      builder: (context, child) {
        final angle = _spinController.value * 2 * pi * direction;
        return Transform.rotate(
          angle: angle,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.yellow,
              border: Border.all(color: AppColors.yellowDark, width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.yellowDark.withValues(alpha: 0.35),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Inner Hub
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: accentColor, width: 2.2),
                  ),
                ),
                // 3 Spoke Teeth
                for (int i = 0; i < 3; i++)
                  Transform.rotate(
                    angle: i * (2 * pi / 3),
                    child: Container(
                      width: 5,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTapeHeadIndicator(Color accentColor, bool isSpinning) {
    return Container(
      width: 44,
      height: 26,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderClay, width: 1.5),
      ),
      child: Center(
        child: Icon(
          widget.isReverse ? Icons.fast_rewind_rounded : Icons.fiber_manual_record_rounded,
          color: isSpinning ? accentColor : AppColors.textMuted,
          size: 16,
        ),
      ),
    );
  }

  Widget _buildVuMeter(Color accentColor, bool isSpinning) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('-20dB', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(width: 8),
        ...List.generate(14, (i) {
          final lit = isSpinning && (i < 9 || (widget.amplitude != null && (widget.amplitude! + 60) / 60 * 14 > i));
          Color dotColor;
          if (i < 8) {
            dotColor = AppColors.primary; // Green
          } else if (i < 11) {
            dotColor = AppColors.yellowDark; // Amber
          } else {
            dotColor = AppColors.coral; // Peak Red
          }

          return Container(
            width: 7,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: lit ? dotColor : dotColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(2),
              boxShadow: lit
                  ? [
                      BoxShadow(
                        color: dotColor.withValues(alpha: 0.5),
                        blurRadius: 4,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
          );
        }),
        const SizedBox(width: 8),
        const Text('+3dB', style: TextStyle(color: AppColors.coralDark, fontSize: 10, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
