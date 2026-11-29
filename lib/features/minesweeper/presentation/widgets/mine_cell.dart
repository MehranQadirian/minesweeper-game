import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/game_controller.dart';
import '../../domain/cell.dart';
import '../../domain/game_state.dart';
import 'cell_glyphs.dart';

/// Time a touch must be held to flag a cell.
const Duration kLongPressDelay = Duration(milliseconds: 350);

/// Renders any cell state and translates raw pointer input into game actions.
///
/// Mouse:  left = reveal (or chord on a number), right = flag,
///         middle or left+right together = chord.
/// Touch:  tap = reveal (or chord on a number), long press = flag.
///
/// Uses a [Listener] instead of gesture recognisers so that taps and long
/// presses never fight each other (or the board's pan/zoom).
class MineCell extends ConsumerStatefulWidget {
  const MineCell({
    super.key,
    required this.index,
    required this.size,
    required this.boardFocus,
  });

  final int index;
  final double size;
  final FocusNode boardFocus;

  @override
  ConsumerState<MineCell> createState() => _MineCellState();
}

class _MineCellState extends ConsumerState<MineCell> {
  bool _hovered = false;
  Timer? _longPressTimer;
  bool _longPressFired = false;
  bool _cancelled = false;
  Offset? _downPosition;
  PointerDeviceKind _kind = PointerDeviceKind.mouse;
  int _buttons = 0;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    super.dispose();
  }

  GameController get _controller => ref.read(gameControllerProvider.notifier);

  void _onDown(PointerDownEvent e) {
    _kind = e.kind;
    _buttons = e.buttons;
    _downPosition = e.localPosition;
    _longPressFired = false;
    _cancelled = false;
    _longPressTimer?.cancel();
    if (e.kind != PointerDeviceKind.mouse) {
      _longPressTimer = Timer(kLongPressDelay, () {
        _longPressFired = true;
        unawaited(HapticFeedback.mediumImpact().catchError((Object _) {}));
        _focusSelf();
        _controller.toggleFlag(widget.index);
      });
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (_kind == PointerDeviceKind.mouse) {
      _buttons |= e.buttons; // second button pressed while the first is held
      return;
    }
    final start = _downPosition;
    if (start != null && (e.localPosition - start).distance > kTouchSlop) {
      _cancelled = true;
      _longPressTimer?.cancel();
    }
  }

  void _onUp(PointerUpEvent e) {
    _longPressTimer?.cancel();
    final skip = _cancelled || _longPressFired;
    final size = context.size;
    final inside = size != null && size.contains(e.localPosition);
    final buttons = _buttons;
    _cancelled = false;
    _longPressFired = false;
    if (skip || !inside) return;

    _focusSelf();
    if (_kind == PointerDeviceKind.mouse) {
      final primary = buttons & kPrimaryMouseButton != 0;
      final secondary = buttons & kSecondaryMouseButton != 0;
      final middle = buttons & kMiddleMouseButton != 0;
      if ((primary && secondary) || middle) {
        _controller.chord(widget.index);
      } else if (secondary) {
        _controller.toggleFlag(widget.index);
      } else if (primary) {
        _primaryAction();
      }
    } else {
      _primaryAction();
    }
  }

  void _onCancel(PointerCancelEvent e) {
    _longPressTimer?.cancel();
    _cancelled = false;
    _longPressFired = false;
  }

  void _primaryAction() {
    final cell = ref.read(gameControllerProvider).game.cells[widget.index];
    if (cell.revealed) {
      _controller.chord(widget.index);
    } else {
      _controller.reveal(widget.index);
    }
  }

  void _focusSelf() {
    ref.read(boardCursorProvider.notifier).set(widget.index);
    widget.boardFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    final index = widget.index;

    final (cell, lost, exploded, over) = ref.watch(
      gameControllerProvider.select((s) {
        final g = s.game;
        return (
          g.cells[index],
          g.status == GameStatus.lost,
          g.explodedIndex == index,
          g.isOver,
        );
      }),
    );
    final focused = ref.watch(boardCursorProvider.select((c) => c == index));

    final size = widget.size;
    final glyph = size * 0.72;
    final incorrectFlag = lost && cell.isFlagged && !cell.isMine;

    Widget? content;
    if (cell.revealed) {
      if (cell.isMine) {
        content = MineGlyph(size: glyph, color: neo.textPrimary);
      } else if (cell.adjacent > 0) {
        content = Text(
          '${cell.adjacent}',
          style: TextStyle(
            color: neo.numberColors[cell.adjacent - 1],
            fontSize: size * 0.52,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        );
      }
    } else if (incorrectFlag) {
      content = MineGlyph(
        size: glyph,
        color: neo.textPrimary,
        crossedOutColor: neo.danger,
      );
    } else if (cell.isFlagged) {
      content = FlagGlyph(
        size: glyph,
        flagColor: neo.danger,
        poleColor: neo.textPrimary,
      );
    } else if (cell.mark == CellMark.question) {
      content = Text(
        '?',
        style: TextStyle(
          color: neo.accent,
          fontSize: size * 0.52,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      );
    }

    final hoverable = !cell.revealed && !over;
    final fill = exploded
        ? neo.danger.withValues(alpha: 0.35)
        : (hoverable && _hovered ? neo.surfaceHover : null);

    final pad = (size * 0.05).clamp(1.0, 2.5);
    Widget body = Padding(
      padding: EdgeInsets.all(pad),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(NeoRadii.sm * 0.6),
          border: focused ? Border.all(color: neo.accent, width: 2) : null,
        ),
        child: NeoSurface(
          elevation: cell.revealed ? NeoElevation.pressed : NeoElevation.raised,
          radius: NeoRadii.sm * 0.6,
          shadowScale: (size / 40).clamp(0.3, 0.7),
          color: fill,
          child: Center(child: content),
        ),
      ),
    );

    body = MouseRegion(
      cursor: hoverable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onCancel,
        child: body,
      ),
    );

    final config = ref.read(gameControllerProvider).game.config;
    final row = config.rowOf(index) + 1;
    final col = config.colOf(index) + 1;
    return Semantics(
      label: 'Row $row, column $col, ${describeCell(cell, incorrectFlag)}',
      button: hoverable || (cell.revealed && cell.adjacent > 0 && !over),
      onTap: over ? null : _primaryAction,
      onLongPress: over || cell.revealed
          ? null
          : () => _controller.toggleFlag(index),
      excludeSemantics: true,
      child: SizedBox(width: size, height: size, child: body),
    );
  }
}

/// Spoken description of a cell state (also used by tests).
String describeCell(Cell cell, bool incorrectFlag) {
  if (cell.revealed) {
    if (cell.isMine) return 'mine';
    if (cell.adjacent == 0) return 'empty';
    return '${cell.adjacent} adjacent '
        '${cell.adjacent == 1 ? 'mine' : 'mines'}';
  }
  if (incorrectFlag) return 'incorrect flag';
  return switch (cell.mark) {
    CellMark.flag => 'flagged',
    CellMark.question => 'question mark',
    CellMark.none => 'hidden',
  };
}
