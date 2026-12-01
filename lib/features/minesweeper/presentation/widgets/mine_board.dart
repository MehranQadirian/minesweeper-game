import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/game_controller.dart';
import '../../application/input_state.dart';
import '../../domain/cell.dart';
import '../../domain/game_config.dart';
import '../../domain/game_state.dart';
import 'board_painter.dart';

/// Board grid with keyboard navigation and pointer input.
///
/// Mouse:  left = reveal (or chord on a number), right = flag,
///         middle or left+right together = chord.
/// Touch:  tap = reveal (or chord on a number), long press = flag.
///         With flag mode on the two are swapped.
///
/// The grid is ONE [CustomPaint] (see board_painter.dart), not a widget per
/// cell, so large boards stay smooth. One [Listener] covers it and maps
/// positions to cells. That makes it possible to (a) ignore a touch as soon
/// as a second finger lands (pinch-zoom never reveals a cell), (b) cancel on
/// movement (panning never reveals a cell), and (c) show press feedback.
///
/// Keys: arrows move the cursor; Space/Enter reveal (chord on a number);
/// F flags; C chords.
/// Padding between the board panel's edge and the first cell.
const double kBoardPadding = NeoSpacing.sm + NeoSpacing.xs;

/// Key of the board's canvas (tests use it to locate cells).
const Key kBoardCanvasKey = ValueKey('board-canvas');

class MineBoard extends ConsumerStatefulWidget {
  const MineBoard({
    super.key,
    required this.cellSize,
    this.viewTransform,
    this.viewportSize,
    this.viewOrigin = Offset.zero,
  }) : assert(
         (viewTransform == null) == (viewportSize == null),
         'viewTransform and viewportSize go together',
       );

  final double cellSize;

  /// Zoom/pan transform of the surrounding viewport. When given, only the
  /// visible cells are drawn. When null, the whole board is drawn.
  final ValueListenable<Matrix4>? viewTransform;
  final Size Function()? viewportSize;

  /// Position of the board canvas inside the zoomable scene.
  final Offset viewOrigin;

  @override
  ConsumerState<MineBoard> createState() => _MineBoardState();
}

class _MineBoardState extends ConsumerState<MineBoard>
    with SingleTickerProviderStateMixin {
  final FocusNode _focus = FocusNode(debugLabel: 'MineBoard');

  // ── rendering state ──
  CellArt? _art;
  final Map<int, CellAnim> _anims = {};
  final Stopwatch _clock = Stopwatch()..start();
  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  /// Bumped when the BASE layer must repaint (visible window / detail level,
  /// atlas, finished animations). Hover/press/animation frames never bump it.
  final ValueNotifier<int> _viewTick = ValueNotifier<int>(0);
  CellAtlas? _atlas;
  CellArt? _atlasArt;
  int _atlasPx = 0;
  bool _atlasFailed = false;
  ViewRange? _lastRange;
  double _dpr = 1;
  bool _reduceMotion = false;
  int _pressStartMs = 0;
  int? _hover;
  bool _cursorVisible = false;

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
  void initState() {
    super.initState();
    widget.viewTransform?.addListener(_onTransform);
  }

  @override
  void dispose() {
    widget.viewTransform?.removeListener(_onTransform);
    _longPressTimer?.cancel();
    _ticker.dispose();
    _frame.dispose();
    _viewTick.dispose();
    _focus.dispose();
    super.dispose();
  }

  ViewWindow? _window() {
    final t = widget.viewTransform;
    final v = widget.viewportSize;
    if (t == null || v == null) return null;
    return ViewWindow(transform: t, viewport: v, origin: widget.viewOrigin);
  }

  /// Repaint only when the set of visible cells (or the level of detail)
  /// changes; smaller pans just move the already-recorded layer.
  void _onTransform() {
    final w = _window();
    if (w == null) return;
    final config = ref.read(gameControllerProvider).game.config;
    final r = w.compute(
      cell: widget.cellSize,
      cols: config.cols,
      rows: config.rows,
      dpr: _dpr,
    );
    final atlasChanged = _ensureAtlas();
    if (r != _lastRange || atlasChanged) {
      _lastRange = r;
      _viewTick.value++;
    }
  }

  /// Keeps the sprite atlas at a resolution matching the zoom (with hysteresis,
  /// so it is rebuilt rarely). Returns true if it was rebuilt.
  bool _ensureAtlas() {
    final art = _art;
    if (art == null || _atlasFailed) return false;
    final scale = widget.viewTransform?.value.getMaxScaleOnAxis() ?? 1.0;
    final need = CellAtlas.tierFor(
      widget.cellSize * (scale <= 0 ? 1.0 : scale) * _dpr,
    );
    final stale = !identical(_atlasArt, art);
    if (!stale && _atlas != null && need <= _atlasPx && need * 2 > _atlasPx) {
      return false; // current tier is good enough
    }
    final built = CellAtlas.build(art, need);
    if (built == null) {
      _atlasFailed = true;
      _atlas = null;
    } else {
      _atlas = built;
      _atlasPx = need;
      _atlasArt = art;
    }
    return true;
  }

  void _ensureTicker() {
    if (!_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final now = _clock.elapsedMilliseconds;
    final before = _anims.length;
    _anims.removeWhere((k, a) => now - a.startMs > 520);
    if (_anims.length != before) _viewTick.value++; // base now draws them
    _frame.value++;
    final holding = ref.read(pressedCellProvider)?.touch ?? false;
    if (_anims.isEmpty && !holding) _ticker.stop();
  }

  void _onCellsChanged(List<Cell>? prev, List<Cell> next) {
    if (prev == null || prev.length != next.length) {
      _anims.clear();
      return;
    }
    if (_reduceMotion) return;
    final now = _clock.elapsedMilliseconds;
    var any = false;
    for (var i = 0; i < next.length; i++) {
      final a = prev[i];
      final b = next[i];
      if (a == b) continue;
      if (!a.revealed && b.revealed) {
        _anims[i] = CellAnim(now, CellAnimKind.reveal);
        any = true;
      } else if (!b.revealed && b.isFlagged && !a.isFlagged) {
        _anims[i] = CellAnim(now, CellAnimKind.flag);
        any = true;
      }
    }
    if (any) _ensureTicker();
  }

  void _onPressedChanged(PressedInfo? prev, PressedInfo? next) {
    if (next == null) return;
    if (prev == null || prev.index != next.index) {
      _pressStartMs = _clock.elapsedMilliseconds;
    }
    if (next.touch) _ensureTicker();
  }

  void _onHover(PointerHoverEvent e) {
    final config = ref.read(gameControllerProvider).game.config;
    final i = _indexAt(e.localPosition, config);
    if (i != _hover) setState(() => _hover = i);
  }

  void _onExit(PointerExitEvent e) {
    if (_hover != null) setState(() => _hover = null);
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
    if (_cursorVisible) setState(() => _cursorVisible = false);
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
    _cursorVisible = true;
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
    final neo = context.neo;
    _dpr = MediaQuery.devicePixelRatioOf(context);
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    var art = _art;
    if (art == null || art.size != widget.cellSize || art.neo != neo) {
      // Old pictures are released by the GC; disposing them here could race
      // with a frame that still references them.
      art = _art = CellArt(neo, widget.cellSize);
    }

    _ensureAtlas();

    ref.listen<List<Cell>>(
      gameControllerProvider.select((s) => s.game.cells),
      _onCellsChanged,
    );
    ref.listen<PressedInfo?>(pressedCellProvider, _onPressedChanged);
    final game = ref.watch(gameControllerProvider.select((s) => s.game));
    final pressed = ref.watch(pressedCellProvider);
    final cursor = ref.watch(boardCursorProvider);
    final config = game.config;
    final window = _window();
    _lastRange = window?.compute(
      cell: widget.cellSize,
      cols: config.cols,
      rows: config.rows,
      dpr: _dpr,
    );

    final base = BoardPainter(
      art: art,
      atlas: _atlas,
      cells: game.cells,
      config: config,
      lost: game.status == GameStatus.lost,
      explodedIndex: game.explodedIndex,
      over: game.isOver,
      anims: _anims,
      window: window,
      dpr: _dpr,
      onPrimary: _controller.primaryAction,
      onFlag: _controller.toggleFlag,
      repaint: _viewTick,
    );
    final overlay = BoardOverlayPainter(
      art: art,
      cells: game.cells,
      config: config,
      lost: game.status == GameStatus.lost,
      explodedIndex: game.explodedIndex,
      over: game.isOver,
      anims: _anims,
      clock: _clock,
      pressed: pressed,
      pressStartMs: _pressStartMs,
      hover: _hover,
      cursor: _cursorVisible ? cursor : null,
      window: window,
      dpr: _dpr,
      repaint: Listenable.merge([_frame, _viewTick]),
    );
    final canvasSize = Size(
      widget.cellSize * config.cols,
      widget.cellSize * config.rows,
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
          softShadows: false, // a big blurred shadow is re-rasterised on every zoom frame
          radius: NeoRadii.lg,
          padding: const EdgeInsets.all(kBoardPadding),
          child: MouseRegion(
            cursor: _hover != null && !game.isOver
                ? SystemMouseCursors.click
                : MouseCursor.defer,
            onHover: _onHover,
            onExit: _onExit,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onDown,
              onPointerMove: _onMove,
              onPointerUp: _onUp,
              onPointerCancel: _onCancel,
              child: Stack(
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      key: kBoardCanvasKey,
                      size: canvasSize,
                      painter: base,
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          willChange: true,
                          painter: overlay,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
