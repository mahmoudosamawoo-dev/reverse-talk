import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Three hairline segments. The current and past stages are filled.
class StageIndicator extends StatelessWidget {
  const StageIndicator(
      {super.key, required this.stage, required this.label, this.count = 3});

  final int stage;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final reduce = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(count, (i) {
          return AnimatedContainer(
            duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsetsDirectional.only(start: 4),
            width: i == stage ? 20 : 8,
            height: 3,
            decoration: BoxDecoration(
              color: i <= stage ? p.ink : p.border,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
