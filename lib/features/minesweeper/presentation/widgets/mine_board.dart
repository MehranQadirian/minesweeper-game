import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/game_controller.dart';
import '../../application/input_state.dart';
import '../../domain/game_config.dart';
import 'mine_cell.dart';

/// Board grid with keyboard navigation and pointer input.
///
/// Mouse:  left = reveal (or chord on a number), right = flag,
///         middle or left+right together = chord.
/// Touch:  tap = reveal (or chord on a number), long press = flag.
///         With flag mode on the two are swapped.
///
/// One [Listener] covers the whole grid and maps positions to cells, instead of
/// one listener per cell. That makes it possible to (a) ignore a touch as soon
/// as a second finger lands (pinch-zoom never reveals a cell), (b) cancel on
/// movement (panning never reveals a cell), and (c) show press feedback.
///
/// Keys: arrows move the cursor; Space/Enter reveal (chord on a number);
/// F flags; C chords.
/// Padding between the board panel's edge and the first cell.
const double kBoardPadding = NeoSpacing.sm + NeoSpacing.xs;

class MineBoard extends ConsumerStatefulWidget {
  const MineBoard({super.key, required this.cellSize});

  final double cellSize;

  @override
  ConsumerState<MineBoard> createState() => _MineBoardState();
}

class _MineBoardState extends ConsumerState<MineBoard> {
  final FocusNode _focus = FocusNode(debugLabel: 'MineBoard');

  final Set<int> _touchPointers = {};
  Timer? _longPressTimer;
  int? _activePointer;
  int? _pressIndex;
  PointerDeviceKind _kind = PointerDeviceKind.mouse;
  int _buttons = 0;
  Offset? _downGlobal;
  bool _fired = false;
  bool _cancelled = false;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  GameController get _controller => ref.read(gameControllerProvider.notifier);

  int? _indexAt(Offset p, GameConfig config) {
    final col = (p.dx / widget.cellSize).floor();
    final row = (p.dy / widget.cellSize).floor();
    if (p.dx < 0 || p.dy < 0 || col >= config.cols || row >= config.rows) {
      return null;
    }
    return config.index(row, col);
  }

  void _setPressed(PressedInfo? value) =>
      ref.read(pressedCellProvider.notifier).set(value);

  void _focusCell(int index) {
    ref.read(boardCursorProvider.notifier).set(index);
    _focus.requestFocus();
  }

  void _haptic(Future<void> Function() fn) =>
      unawaited(fn().catchError((Object _) {}));

  /// Forgets the current press (a second finger, movement, or the end of it).
  void _clearPress() {
    _longPressTimer?.cancel();
    _activePointer = null;
    _pressIndex = null;
    _fired = false;
    _cancelled = false;
    _setPressed(null);
  }

  /// Makes the current press do nothing; it stays "owned" until its pointer
  /// goes up so the stray `up` is ignored.
  void _abortPress() {
    _longPressTimer?.cancel();
    _cancelled = true;
    _setPressed(null);
  }

  void _onDown(PointerDownEvent e) {
    final touch = e.kind != PointerDeviceKind.mouse;
    if (touch) {
      _touchPointers.add(e.pointer);
      if (_touchPointers.length > 1) {
        // Second finger: this is a pinch/pan gesture, not a tap.
        _abortPress();
        return;
      }
    }
    final config = ref.read(gameControllerProvider).game.config;
    final index = _indexAt(e.localPosition, config);
    if (index == null) return;
    _longPressTimer?.cancel();
    _activePointer = e.pointer;
    _pressIndex = index;
    _kind = e.kind;
    _buttons = e.buttons;
    _downGlobal = e.position;
    _fired = false;
    _cancelled = false;
    _setPressed((index: index, touch: touch));
    if (touch) _longPressTimer = Timer(kLongPressDelay, _onLongPress);
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _activePointer) return;
    if (_kind == PointerDeviceKind.mouse) {
      _buttons |= e.buttons; // second button pressed while the first is held
      return;
    }
    final start = _downGlobal;
    if (!_cancelled &&
        start != null &&
        (e.position - start).distance > kTouchSlop) {
      _abortPress(); // the finger is dragging (pan), not pressing
    }
  }

  void _onUp(PointerUpEvent e) {
    _touchPointers.remove(e.pointer);
    if (e.pointer != _activePointer) return;
    final index = _pressIndex;
    final skip = _cancelled || _fired;
    final kind = _kind;
    final buttons = _buttons;
    _clearPress();
    if (index == null || skip) return;

    final config = ref.read(gameControllerProvider).game.config;
    if (_indexAt(e.localPosition, config) != index) return; // slid off the cell

    _focusCell(index);
    if (kind == PointerDeviceKind.mouse) {
      final primary = buttons & kPrimaryMouseButton != 0;
      final secondary = buttons & kSecondaryMouseButton != 0;
      final middle = buttons & kMiddleMouseButton != 0;
      if ((primary && secondary) || middle) {
        _controller.chord(index);
      } else if (secondary) {
        _controller.toggleFlag(index);
      } else if (primary) {
        _controller.primaryAction(index);
      }
    } else {
      _touchTap(index);
    }
  }

  void _onCancel(PointerCancelEvent e) {
    _touchPointers.remove(e.pointer);
    if (e.pointer == _activePointer) _clearPress();
  }

  void _touchTap(int index) {
    final cell = ref.read(gameControllerProvider).game.cells[index];
    if (ref.read(flagModeProvider) && !cell.revealed) {
      _haptic(HapticFeedback.lightImpact);
      _controller.toggleFlag(index);
    } else {
      _controller.primaryAction(index);
    }
  }

  void _onLongPress() {
    final index = _pressIndex;
    if (index == null || _cancelled) return;
    _fired = true;
    _setPressed(null);
    _haptic(HapticFeedback.mediumImpact);
    _focusCell(index);
    if (ref.read(flagModeProvider)) {
      _controller.primaryAction(index);
    } else {
      _controller.toggleFlag(index);
    }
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
          padding: const EdgeInsets.all(kBoardPadding),
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onDown,
            onPointerMove: _onMove,
            onPointerUp: _onUp,
            onPointerCancel: _onCancel,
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
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
