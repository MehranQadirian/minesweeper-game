import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Original vector mine drawing (no copyrighted assets).
class MineGlyph extends StatelessWidget {
  const MineGlyph({
    super.key,
    required this.size,
    required this.color,
    this.crossedOutColor,
  });

  final double size;
  final Color color;

  /// When set, draws a cross over the mine (incorrect flag after a loss).
  final Color? crossedOutColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MinePainter(color, crossedOutColor),
    );
  }
}

/// Draws the mine into [size]. Top-level so the board can record it into
/// cached pictures without building widgets.
void paintMineGlyph(Canvas canvas, Size size, Color color, Color? cross) {
  final c = size.center(Offset.zero);
  final r = size.width * 0.24;
  final spike = Paint()
    ..color = color
    ..strokeWidth = size.width * 0.07
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    canvas.drawLine(
      c + Offset(math.cos(a), math.sin(a)) * r,
      c + Offset(math.cos(a), math.sin(a)) * (r * 1.8),
      spike,
    );
  }
  canvas.drawCircle(c, r, Paint()..color = color);
  canvas.drawCircle(
    c + Offset(-r * 0.35, -r * 0.35),
    r * 0.28,
    Paint()..color = Colors.white.withValues(alpha: 0.85),
  );
  if (cross != null) {
    final p = Paint()
      ..color = cross
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;
    final m = size.width * 0.14;
    canvas.drawLine(Offset(m, m), Offset(size.width - m, size.height - m), p);
    canvas.drawLine(Offset(size.width - m, m), Offset(m, size.height - m), p);
  }
}

class _MinePainter extends CustomPainter {
  _MinePainter(this.color, this.cross);

  final Color color;
  final Color? cross;

  @override
  void paint(Canvas canvas, Size size) =>
      paintMineGlyph(canvas, size, color, cross);

  @override
  bool shouldRepaint(_MinePainter old) =>
      old.color != color || old.cross != cross;
}

/// Original vector flag drawing.
class FlagGlyph extends StatelessWidget {
  const FlagGlyph({
    super.key,
    required this.size,
    required this.flagColor,
    required this.poleColor,
  });

  final double size;
  final Color flagColor;
  final Color poleColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _FlagPainter(flagColor, poleColor),
    );
  }
}

/// Draws the flag into [size] (top-level, see [paintMineGlyph]).
void paintFlagGlyph(Canvas canvas, Size size, Color flagColor, Color poleColor) {
  final w = size.width;
  final pole = Paint()
    ..color = poleColor
    ..strokeWidth = w * 0.08
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(Offset(w * 0.42, w * 0.18), Offset(w * 0.42, w * 0.82), pole);
  canvas.drawLine(Offset(w * 0.25, w * 0.82), Offset(w * 0.62, w * 0.82), pole);
  final flag = Path()
    ..moveTo(w * 0.42, w * 0.16)
    ..lineTo(w * 0.78, w * 0.32)
    ..lineTo(w * 0.42, w * 0.5)
    ..close();
  canvas.drawPath(flag, Paint()..color = flagColor);
}

class _FlagPainter extends CustomPainter {
  _FlagPainter(this.flagColor, this.poleColor);

  final Color flagColor;
  final Color poleColor;

  @override
  void paint(Canvas canvas, Size size) =>
      paintFlagGlyph(canvas, size, flagColor, poleColor);

  @override
  bool shouldRepaint(_FlagPainter old) =>
      old.flagColor != flagColor || old.poleColor != poleColor;
}
