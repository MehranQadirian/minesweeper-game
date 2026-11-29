import 'package:flutter/material.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';

/// Replaces the board while paused so the position cannot be studied for free.
class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    return NeoSurface(
      elevation: NeoElevation.floating,
      radius: NeoRadii.lg,
      padding: const EdgeInsets.all(NeoSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.pause_circle_outline, size: 48, color: neo.textSecondary),
          const SizedBox(height: NeoSpacing.sm),
          Text(
            'Paused',
            style: TextStyle(
              color: neo.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: NeoSpacing.md),
          NeoButton(
            semanticLabel: 'Resume game',
            onPressed: onResume,
            child: const Text('Resume'),
          ),
        ],
      ),
    );
  }
}
