import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';

bool get _isTouchPlatform =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Concise how-to-play dialog; shown once on first launch and from the "?" button.
Future<void> showHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const HelpDialog(),
  );
}

class HelpDialog extends StatelessWidget {
  const HelpDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    final touch = _isTouchPlatform;

    Widget line(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: NeoSpacing.sm),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$title  ',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            TextSpan(text: body),
          ],
        ),
        style: TextStyle(color: neo.textPrimary, height: 1.35),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: NeoSurface(
          elevation: NeoElevation.floating,
          radius: NeoRadii.lg,
          padding: const EdgeInsets.all(NeoSpacing.lg),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'How to play',
                    style: TextStyle(
                      color: neo.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: NeoSpacing.md),
                line(
                  'Goal',
                  'Reveal every safe cell without hitting a mine. '
                      'A number shows how many mines touch that cell.',
                ),
                if (touch) ...[
                  line('Tap', 'reveals a cell.'),
                  line(
                    'Hold',
                    'a cell until the ring fills to place or remove a flag.',
                  ),
                  line(
                    'Flag button',
                    'turns on flag mode: tap places flags, hold reveals. '
                        'The most reliable way to flag.',
                  ),
                  line(
                    'Tap a number',
                    'when its flags match, opens the '
                        'remaining neighbours (chording).',
                  ),
                  line(
                    'Pinch, drag, + / −',
                    'zoom and pan. The fit button shows the whole board.',
                  ),
                ] else ...[
                  line('Left click', 'reveals a cell.'),
                  line('Right click', 'places or removes a flag.'),
                  line(
                    'Chording',
                    'click a number (or middle-click, or press '
                        'both buttons) when its flags match.',
                  ),
                  line(
                    'Keyboard',
                    'arrows move, Space reveals, F flags, '
                        'C chords, F2 starts a new game, P pauses.',
                  ),
                ],
                line('First move', 'is always safe and opens an area.'),
                const SizedBox(height: NeoSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: NeoButton(
                    semanticLabel: 'Close help',
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
