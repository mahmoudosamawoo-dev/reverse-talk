import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class Bouncy3DButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Color primaryColor;
  final Color shadowColor;
  final double height;
  final double? width;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final bool isFullWidth;
  final bool animateGlow;

  const Bouncy3DButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.primaryColor = AppColors.primary,
    this.shadowColor = AppColors.primaryDark,
    this.height = 56,
    this.width,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.isFullWidth = true,
    this.animateGlow = false,
  });

  @override
  State<Bouncy3DButton> createState() => _Bouncy3DButtonState();
}

class _Bouncy3DButtonState extends State<Bouncy3DButton>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  late AnimationController _glowController;

  static const double _depth = 5.0;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (widget.animateGlow) {
      _glowController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant Bouncy3DButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animateGlow && !_glowController.isAnimating) {
      _glowController.repeat(reverse: true);
    } else if (!widget.animateGlow && _glowController.isAnimating) {
      _glowController.stop();
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.onPressed == null) return;
    HapticFeedback.lightImpact();
    setState(() => _isPressed = true);
  }

  void _handleTapUp(TapUpDetails details) {
    if (widget.onPressed == null) return;
    setState(() => _isPressed = false);
    widget.onPressed?.call();
  }

  void _handleTapCancel() {
    if (widget.onPressed == null) return;
    setState(() => _isPressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final topOffset = _isPressed ? _depth - 1.0 : 0.0;
    final shadowHeight = _isPressed ? 1.5 : _depth;

    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, child) {
        return GestureDetector(
          onTapDown: enabled ? _handleTapDown : null,
          onTapUp: enabled ? _handleTapUp : null,
          onTapCancel: enabled ? _handleTapCancel : null,
          child: Container(
            width: widget.isFullWidth ? double.infinity : widget.width,
            height: widget.height + _depth,
            decoration: widget.animateGlow && enabled
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    boxShadow: [
                      BoxShadow(
                        color: widget.primaryColor.withValues(
                          alpha: 0.3 + (_glowController.value * 0.3),
                        ),
                        blurRadius: 16 + (_glowController.value * 10),
                        spreadRadius: 1 + (_glowController.value * 2),
                      ),
                    ],
                  )
                : null,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 3D bottom bevel/shadow layer
                Positioned(
                  top: _depth,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: enabled ? widget.shadowColor : const Color(0xFFCCC7BC),
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                    ),
                  ),
                ),

                // Top pushable button face with micro spring animation
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 70),
                  curve: Curves.easeOutQuad,
                  top: topOffset,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: widget.height,
                    padding: widget.padding,
                    decoration: BoxDecoration(
                      color: enabled ? widget.primaryColor : const Color(0xFFE2DED5),
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      border: Border.all(
                        color: enabled
                            ? Colors.white.withValues(alpha: 0.35)
                            : Colors.black.withValues(alpha: 0.05),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2B2D38).withValues(alpha: 0.12),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: widget.child,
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
}
