import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/game_controller.dart';
import 'mine_cell.dart';

/// Board grid with keyboard navigation.
///
/// Keys: arrows move the cursor; Space/Enter reveal (chord on a number);
/// F flags; C chords.
class MineBoard extends ConsumerStatefulWidget {
  const MineBoard({super.key, required this.cellSize});

  final double cellSize;

  @override
  ConsumerState<MineBoard> createState() => _MineBoardState();
}

class _MineBoardState extends ConsumerState<MineBoard> {
  final FocusNode _focus = FocusNode(debugLabel: 'MineBoard');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final config = ref.read(gameControllerProvider).game.config;
    final cursorNotifier = ref.read(boardCursorProvider.notifier);
    final cursor = ref.read(boardCursorProvider) ?? 0;
    final controller = ref.read(gameControllerProvider.notifier);
    final key = event.logicalKey;

    int row = config.rowOf(cursor);
    int col = config.colOf(cursor);
    if (key == LogicalKeyboardKey.arrowUp) {
      row = (row - 1).clamp(0, config.rows - 1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      row = (row + 1).clamp(0, config.rows - 1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      col = (col - 1).clamp(0, config.cols - 1);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      col = (col + 1).clamp(0, config.cols - 1);
    } else if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      final cell = ref.read(gameControllerProvider).game.cells[cursor];
      if (cell.revealed) {
        controller.chord(cursor);
      } else {
        controller.reveal(cursor);
      }
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.keyF) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      controller.toggleFlag(cursor);
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.keyC) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      controller.chord(cursor);
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }
    cursorNotifier.set(config.index(row, col));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(
      gameControllerProvider.select((s) => s.game.config),
    );
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        final notifier = ref.read(boardCursorProvider.notifier);
        if (!focused) {
          notifier.set(null);
        } else if (ref.read(boardCursorProvider) == null) {
          notifier.set(0);
        }
      },
      child: Semantics(
        label:
            'Minesweeper board, ${config.rows} rows by ${config.cols} columns',
        container: true,
        child: NeoSurface(
          elevation: NeoElevation.floating,
          radius: NeoRadii.lg,
          padding: const EdgeInsets.all(NeoSpacing.sm + NeoSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 0; r < config.rows; r++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var c = 0; c < config.cols; c++)
                      MineCell(
                        key: ValueKey(r * config.cols + c),
                        index: r * config.cols + c,
                        size: widget.cellSize,
                        boardFocus: _focus,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
