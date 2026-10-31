import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Voice Memos style: a hairline ring around a red disc that
/// morphs into a rounded square while recording.
class RecordButton extends StatelessWidget {
  const RecordButton({
    super.key,
    required this.isRecording,
    required this.onTap,
    required this.label,
  });

  final bool isRecording;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final d = MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: d,
          curve: Curves.easeOutCubic,
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surface,
            border: Border.all(
              color: isRecording ? p.record : p.border,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: d,
            curve: Curves.easeOutCubic,
            width: isRecording ? 28 : 64,
            height: isRecording ? 28 : 64,
            decoration: BoxDecoration(
              color: p.record,
              borderRadius: BorderRadius.circular(isRecording ? 7 : 32),
            ),
          ),
        ),
      ),
    );
  }
}
