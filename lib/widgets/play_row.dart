import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// One hairline row: label on the start side, play/pause on the end side.
/// [trailing] sits outside the tap area so it keeps its own semantics.
class PlayRow extends StatelessWidget {
  const PlayRow({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.isPlaying,
    required this.onTap,
    this.trailing,
    this.emphasized = false,
  });

  final String label;
  final String semanticLabel;
  final bool isPlaying;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isPlaying ? p.ink : p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: semanticLabel,
              excludeSemantics: true,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: p.text,
                              fontSize: emphasized ? 17 : 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isPlaying ? p.ink : Colors.transparent,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.ink),
                          ),
                          child: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: isPlaying ? p.onInk : p.ink,
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (trailing != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: trailing!,
            ),
        ],
      ),
    );
  }
}
