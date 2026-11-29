import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../application/game_controller.dart';
import '../../application/input_state.dart';
import '../../domain/cell.dart';
import '../../domain/game_state.dart';
import 'cell_glyphs.dart';

/// Renders any cell state. Pointer input is handled once for the whole grid by
/// `MineBoard` (so pinch-zoom, panning and taps never fight each other); this
/// widget only draws, animates and exposes accessibility actions.
///
/// Depth language (the whole point of Neomorphism, kept unambiguous):
/// * hidden cell      – raised, convex, with a light + dark shadow pair
/// * pressed cell     – half pushed in while a finger is on it
/// * flagged cell     – raised, tinted red, flag glyph
/// * question cell    – raised, tinted blue, "?" glyph
/// * revealed cell    – deeply inset, darker fill, inner shadows
class MineCell extends ConsumerStatefulWidget {
  const MineCell({super.key, required this.index, required this.size});

  final int index;
  final double size;

  @override
  ConsumerState<MineCell> createState() => _MineCellState();
}

class _MineCellState extends ConsumerState<MineCell> {
  bool _hovered = false;

  GameController get _controller => ref.read(gameControllerProvider.notifier);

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
    // null = not pressed, false = mouse, true = finger.
    final pressedTouch = ref.watch(
      pressedCellProvider.select((p) => p?.index == index ? p!.touch : null),
    );

    final size = widget.size;
    final glyph = size * 0.7;
    final incorrectFlag = lost && cell.isFlagged && !cell.isMine;

    // (kind, widget) – the kind keys the pop-in animation so it replays only
    // when the content actually changes.
    String kind = 'none';
    Widget? content;
    if (cell.revealed) {
      if (cell.isMine) {
        kind = 'mine';
        content = MineGlyph(size: glyph, color: neo.textPrimary);
      } else if (cell.adjacent > 0) {
        kind = 'n${cell.adjacent}';
        content = Text(
          '${cell.adjacent}',
          style: TextStyle(
            color: neo.numberColors[cell.adjacent - 1],
            fontSize: size * 0.54,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        );
      }
    } else if (incorrectFlag) {
      kind = 'wrong';
      content = MineGlyph(
        size: glyph,
        color: neo.textPrimary,
        crossedOutColor: neo.danger,
      );
    } else if (cell.isFlagged) {
      kind = 'flag';
      content = FlagGlyph(
        size: glyph,
        flagColor: neo.danger,
        poleColor: neo.textPrimary,
      );
    } else if (cell.mark == CellMark.question) {
      kind = 'question';
      content = Text(
        '?',
        style: TextStyle(
          color: neo.accent,
          fontSize: size * 0.54,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      );
    }

    if (content != null) {
      content = _PopIn(
        key: ValueKey(kind),
        // Flags drop in with a springy overshoot; everything else is a soft pop.
        curve: kind == 'flag' ? Curves.elasticOut : Curves.easeOutBack,
        duration: kind == 'flag' ? NeoMotion.medium * 2 : NeoMotion.medium,
        child: content,
      );
    }

    final hidden = !cell.revealed;
    final hoverable = hidden && !over;

    Color? fill;
    if (exploded) {
      fill = Color.alphaBlend(neo.danger.withValues(alpha: 0.4), neo.insetFill);
    } else if (hidden && cell.isFlagged && !incorrectFlag) {
      fill = Color.alphaBlend(neo.danger.withValues(alpha: 0.16), neo.surface);
    } else if (hidden && cell.mark == CellMark.question) {
      fill = Color.alphaBlend(neo.accent.withValues(alpha: 0.14), neo.surface);
    } else if (hoverable && _hovered) {
      fill = neo.surfaceHover;
    }

    final double depth = cell.revealed
        ? 1
        : (pressedTouch != null && !over ? 0.55 : 0);

    Widget body = RepaintBoundary(
      // Each cell paints into its own layer: an animating cell (press ring,
      // reveal) never forces the other few hundred cells to repaint.
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: depth),
        duration: NeoMotion.adapt(context, NeoMotion.fast),
        curve: NeoMotion.curve,
        builder: (context, t, child) => CustomPaint(
          painter: _CellPainter(
            t: t,
            fill: fill,
            neo: neo,
            focusColor: focused ? neo.accent : null,
          ),
          child: child,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (content != null) Center(child: content),
            if (pressedTouch == true && hidden && !over)
              Positioned.fill(
                child: IgnorePointer(child: _LongPressRing(color: neo.accent)),
              ),
          ],
        ),
      ),
    );

    body = MouseRegion(
      cursor: hoverable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: body,
    );

    final config = ref.read(gameControllerProvider).game.config;
    final row = config.rowOf(index) + 1;
    final col = config.colOf(index) + 1;
    return Semantics(
      label: 'Row $row, column $col, ${describeCell(cell, incorrectFlag)}',
      button: hoverable || (cell.revealed && cell.adjacent > 0 && !over),
      onTap: over ? null : () => _controller.primaryAction(index),
      onLongPress: over || cell.revealed
          ? null
          : () => _controller.toggleFlag(index),
      excludeSemantics: true,
      child: SizedBox(width: size, height: size, child: body),
    );
  }
}

/// Draws one cell with plain fills (no blur filters, which are far too slow
/// to repeat for hundreds of cells on a phone). Soft edges come from a few
/// stacked, offset, low-alpha shapes.
///
/// t = 0: raised (light edge top-left, dark edge bottom-right, convex face)
/// t = 1: inset  (dark inner edge top-left, light inner edge bottom-right)
class _CellPainter extends CustomPainter {
  const _CellPainter({
    required this.t,
    required this.fill,
    required this.neo,
    required this.focusColor,
  });

  final double t;
  final Color? fill;
  final NeoTheme neo;
  final Color? focusColor;

  @override
  void paint(Canvas canvas, Size size) {
    final e = size.shortestSide * 0.07; // relief extent
    final face = (Offset.zero & size).deflate(e);
    final rr = RRect.fromRectAndRadius(
      face,
      Radius.circular(face.shortestSide * 0.24),
    );
    final raised = 1 - t;

    if (raised > 0.01) {
      for (var i = 1; i <= 3; i++) {
        final o = e * i / 3;
        canvas.drawRRect(
          rr.shift(Offset(o, o)),
          Paint()
            ..color = neo.shadow.withValues(alpha: neo.shadow.a * 0.3 * raised),
        );
        canvas.drawRRect(
          rr.shift(Offset(-o, -o)),
          Paint()
            ..color = neo.highlight.withValues(
              alpha: neo.highlight.a * 0.45 * raised,
            ),
        );
      }
    }

    final base = fill ?? neo.surface;
    final inset = fill ?? neo.insetFill;
    final top = Color.lerp(Color.lerp(base, neo.highlight, 0.35), inset, t)!;
    final bottom = Color.lerp(Color.lerp(base, neo.shadow, 0.12), inset, t)!;
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ).createShader(face),
    );

    if (t > 0.01) {
      canvas.save();
      canvas.clipRRect(rr);
      for (var i = 1; i <= 3; i++) {
        final d = e * 0.9 * i / 3;
        final dark = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(face.inflate(e * 2))
          ..addRRect(rr.shift(Offset(d, d)));
        canvas.drawPath(
          dark,
          Paint()
            ..color = neo.insetDark.withValues(alpha: neo.insetDark.a * 0.28 * t),
        );
        final light = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(face.inflate(e * 2))
          ..addRRect(rr.shift(Offset(-d, -d)));
        canvas.drawPath(
          light,
          Paint()
            ..color = neo.insetLight.withValues(
              alpha: neo.insetLight.a * 0.35 * t,
            ),
        );
      }
      canvas.restore();
    }

    if (focusColor != null) {
      canvas.drawRRect(
        rr.deflate(1.25),
        Paint()
          ..color = focusColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(_CellPainter old) =>
      old.t != t ||
      old.fill != fill ||
      old.neo != neo ||
      old.focusColor != focusColor;
}

/// Scale in when first shown (or when [key] changes). No opacity layer: that
/// would need an offscreen buffer per cell.
class _PopIn extends StatelessWidget {
  const _PopIn({
    super.key,
    required this.child,
    required this.curve,
    required this.duration,
  });

  final Widget child;
  final Curve curve;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: NeoMotion.adapt(context, duration),
      curve: curve,
      child: child,
      builder: (context, v, child) =>
          Transform.scale(scale: 0.4 + 0.6 * v, child: child),
    );
  }
}

/// Ring that fills while a finger is held: shows when a long press will fire.
class _LongPressRing extends StatelessWidget {
  const _LongPressRing({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: kLongPressDelay,
      builder: (context, v, _) =>
          CustomPaint(painter: _RingPainter(v, color)),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Appear after the first 20 % so a quick tap shows no flicker.
    final p = ((progress - 0.2) / 0.8).clamp(0.0, 1.0);
    if (p <= 0) return;
    final r = size.shortestSide * 0.36;
    canvas.drawArc(
      Rect.fromCircle(center: size.center(Offset.zero), radius: r),
      -math.pi / 2,
      2 * math.pi * p,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(2.5, size.shortestSide * 0.09),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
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
