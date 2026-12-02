import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/design/neo_theme.dart';
import '../../application/input_state.dart';
import '../../domain/cell.dart';
import '../../domain/game_config.dart';
import 'cell_glyphs.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The whole board is drawn on canvases, not with one widget per cell.
//
// BASE layer (BoardPainter): every static cell is ONE textured quad of a sprite
//   atlas (ui.Image, rasterised once per theme/zoom tier) submitted with a single
//   drawRawAtlas call. It repaints only when the cells, the visible window or
//   the atlas change. Mouse hover, a pressed finger and animations never touch it.
// OVERLAY layer (BoardOverlayPainter): draws only the few cells that are
//   animating, hovered, pressed or under the keyboard cursor.
// Only cells in the viewport (+margin) are submitted, and zoomed far out the
// cells become flat rectangles (level of detail).
// ─────────────────────────────────────────────────────────────────────────────

/// Index of every distinct static cell look (indexes [CellArt.sprites]).
abstract final class Look {
  static const int hidden = 0;
  static const int flag = 1;
  static const int question = 2;
  static const int wrongFlag = 3;
  static const int empty = 4; // revealed, 0 neighbours; n1..n8 = empty + n
  static const int mine = 13;
  static const int exploded = 14;
  static const int count = 15;
}

bool isRevealedLook(int look) => look >= Look.empty;

int lookOf(Cell cell, {required bool lost, required bool exploded}) {
  if (exploded) return Look.exploded;
  if (cell.revealed) {
    if (cell.isMine) return Look.mine;
    return Look.empty + cell.adjacent;
  }
  if (lost && cell.isFlagged && !cell.isMine) return Look.wrongFlag;
  if (cell.isFlagged) return Look.flag;
  if (cell.mark == CellMark.question) return Look.question;
  return Look.hidden;
}

/// Spoken description of a cell state.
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

enum CellAnimKind { reveal, flag }

/// A short-lived animation of one cell (started by the board state).
class CellAnim {
  const CellAnim(this.startMs, this.kind);

  final int startMs;
  final CellAnimKind kind;
}

RRect faceRRect(double size) {
  final e = size * 0.07; // relief extent
  final face = Rect.fromLTWH(0, 0, size, size).deflate(e);
  return RRect.fromRectAndRadius(face, Radius.circular(face.shortestSide * 0.24));
}

/// Plain fills (no blur filters; far too slow to repeat for many cells).
/// Soft edges come from a few stacked, offset, low-alpha shapes.
///
/// [t] = 0: raised (light edge top-left, dark edge bottom-right, convex face)
/// [t] = 1: inset  (dark inner edge top-left, light inner edge bottom-right)
/// Glass variant of a cell: frosted translucent tile with a bright rim; a
/// revealed cell is a darker, nearly opaque "dent" so the two states stay
/// unmistakable. Only blur-free shapes (same cost as the neomorphic face).
void _paintGlassFace(
  Canvas canvas,
  double size,
  NeoTheme neo,
  double t,
  Color? fill,
  RRect rr,
  double e,
) {
  final dark = neo.brightness == Brightness.dark;
  final raised = 1 - t;
  final face = rr.outerRect;
  if (raised > 0.01) {
    for (var i = 1; i <= 2; i++) {
      canvas.drawRRect(
        rr.shift(Offset(0, e * 0.8 * i)),
        Paint()
          ..color = neo.shadow.withValues(alpha: (dark ? 0.3 : 0.2) * raised),
      );
    }
  }
  final inset = fill ?? neo.insetFill;
  final Color top;
  final Color bottom;
  if (fill != null && t < 0.5) {
    top = Color.alphaBlend(fill.withValues(alpha: 0.7), neo.surface);
    bottom = Color.alphaBlend(fill.withValues(alpha: 0.5), neo.surface);
  } else {
    top = Color.lerp(
      Colors.white.withValues(alpha: dark ? 0.16 : 0.62),
      inset.withValues(alpha: 0.82),
      t,
    )!;
    bottom = Color.lerp(
      Colors.white.withValues(alpha: dark ? 0.06 : 0.3),
      inset.withValues(alpha: 0.95),
      t,
    )!;
  }
  canvas.drawRRect(
    rr,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [top, bottom],
      ).createShader(face),
  );
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1, size * 0.025)
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(
          Colors.white.withValues(alpha: dark ? 0.4 : 0.9),
          neo.insetDark.withValues(alpha: 0.7),
          t,
        )!,
        Color.lerp(
          Colors.white.withValues(alpha: dark ? 0.05 : 0.15),
          neo.insetLight.withValues(alpha: 0.5),
          t,
        )!,
      ],
    ).createShader(face);
  canvas.drawRRect(rr.deflate(0.5), rim);
}

void paintCellFace(
  Canvas canvas,
  double size,
  NeoTheme neo,
  double t,
  Color? fill,
) {
  final e = size * 0.07; // relief extent
  final face = Rect.fromLTWH(0, 0, size, size).deflate(e);
  final rr = RRect.fromRectAndRadius(
    face,
    Radius.circular(face.shortestSide * 0.24),
  );
  final raised = 1 - t;

  if (neo.glass) {
    _paintGlassFace(canvas, size, neo, t, fill, rr, e);
    return;
  }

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
}

/// Everything needed to draw cells of one size/theme: cached sprites, cached
/// text layouts and flat (low-detail) colours. Rebuilt only when the cell size
/// or the theme changes.
class CellArt {
  CellArt(this.neo, this.size) {
    _digits = [
      null,
      for (var n = 1; n <= 8; n++)
        _text('$n', neo.numberColors[n - 1], size * 0.54),
    ];
    _question = _text('?', neo.accent, size * 0.54);
    sprites = [for (var look = 0; look < Look.count; look++) _record(look)];
    flat = [for (var look = 0; look < Look.count; look++) _flatColor(look)];
  }

  final NeoTheme neo;
  final double size;
  late final List<ui.Picture> sprites;
  late final List<Color> flat;
  late final List<TextPainter?> _digits;
  late final TextPainter _question;

  TextPainter _text(String s, Color color, double fontSize) => TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  Color? fillFor(int look) {
    if (look == Look.flag) {
      return Color.alphaBlend(neo.danger.withValues(alpha: 0.16), neo.surface);
    }
    if (look == Look.question) {
      return Color.alphaBlend(neo.accent.withValues(alpha: 0.14), neo.surface);
    }
    if (look == Look.exploded) {
      return Color.alphaBlend(
        neo.danger.withValues(alpha: 0.4),
        neo.insetFill,
      );
    }
    return null;
  }

  Color _flatColor(int look) {
    if (look == Look.hidden) return Color.lerp(neo.surface, neo.highlight, 0.5)!;
    if (look == Look.flag) return neo.danger;
    if (look == Look.question) return neo.accent;
    if (look == Look.wrongFlag) {
      return Color.alphaBlend(neo.danger.withValues(alpha: 0.5), neo.insetFill);
    }
    if (look == Look.empty) return neo.insetFill;
    if (look == Look.mine) {
      return Color.alphaBlend(
        neo.textPrimary.withValues(alpha: 0.7),
        neo.insetFill,
      );
    }
    if (look == Look.exploded) return neo.danger;
    return Color.alphaBlend(
      neo.numberColors[look - Look.empty - 1].withValues(alpha: 0.45),
      neo.insetFill,
    );
  }

  void _paintText(Canvas canvas, TextPainter tp) =>
      tp.paint(canvas, Offset((size - tp.width) / 2, (size - tp.height) / 2));

  /// Content of a cell (flag, mine, digit, ?) scaled around its centre.
  void paintGlyph(Canvas canvas, int look, double scale) {
    if (look == Look.hidden || look == Look.empty) return;
    final g = size * 0.7;
    canvas.save();
    canvas.translate(size / 2, size / 2);
    canvas.scale(scale);
    canvas.translate(-size / 2, -size / 2);
    if (look == Look.flag) {
      canvas.translate((size - g) / 2, (size - g) / 2);
      paintFlagGlyph(canvas, Size.square(g), neo.danger, neo.textPrimary);
    } else if (look == Look.wrongFlag) {
      canvas.translate((size - g) / 2, (size - g) / 2);
      paintMineGlyph(canvas, Size.square(g), neo.textPrimary, neo.danger);
    } else if (look == Look.mine || look == Look.exploded) {
      canvas.translate((size - g) / 2, (size - g) / 2);
      paintMineGlyph(canvas, Size.square(g), neo.textPrimary, null);
    } else if (look == Look.question) {
      _paintText(canvas, _question);
    } else {
      _paintText(canvas, _digits[look - Look.empty]!);
    }
    canvas.restore();
  }

  ui.Picture _record(int look) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, size));
    paintCellFace(
      canvas,
      size,
      neo,
      isRevealedLook(look) ? 1.0 : 0.0,
      fillFor(look),
    );
    paintGlyph(canvas, look, 1);
    return recorder.endRecording();
  }

  /// Uncached drawing for the few cells that are animating / pressed / hovered.
  void paintDynamic(
    Canvas canvas,
    int look,
    double t,
    double glyphScale,
    Color? fill,
  ) {
    paintCellFace(canvas, size, neo, t, fill ?? fillFor(look));
    paintGlyph(canvas, look, glyphScale);
  }

  void paintFocus(Canvas canvas) {
    canvas.drawRRect(
      faceRRect(size).deflate(1.25),
      Paint()
        ..color = neo.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  /// Light veil over a hovered hidden cell (drawn on the overlay layer).
  void paintHover(Canvas canvas) => canvas.drawRRect(
    faceRRect(size),
    Paint()..color = neo.highlight.withValues(alpha: neo.highlight.a * 0.4),
  );

  /// Dark veil over a cell a finger / button is pressing.
  void paintPressed(Canvas canvas) => canvas.drawRRect(
    faceRRect(size),
    Paint()..color = neo.insetDark.withValues(alpha: neo.insetDark.a * 0.25),
  );
}

/// Sprite atlas: all cell looks in one GPU image, so the whole visible board is
/// a single drawRawAtlas call. Resolution follows the zoom (power-of-two-ish
/// tiers) so cells stay crisp without re-rasterising on every zoom frame.
class CellAtlas {
  CellAtlas._(this.image, this.px, this.lookRects);

  final ui.Image image;
  final int px;

  /// left, top, right, bottom (atlas pixels) per look.
  final Float32List lookRects;

  static const int _perRow = 8;
  static const int _pad = 2;
  static const List<int> _tiers = [32, 48, 64, 96, 128, 192, 256, 384];

  /// Smallest resolution tier with at least [devicePx] pixels per cell.
  static int tierFor(double devicePx) {
    for (final t in _tiers) {
      if (t >= devicePx) return t;
    }
    return _tiers.last;
  }

  /// Returns null if the platform cannot create the image synchronously; the
  /// painter then falls back to replaying pictures.
  static CellAtlas? build(CellArt art, int px) {
    try {
      final slotSize = px + 2 * _pad;
      final rows = (Look.count + _perRow - 1) ~/ _perRow;
      final w = _perRow * slotSize;
      final h = rows * slotSize;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      );
      final rects = Float32List(Look.count * 4);
      final k = px / art.size;
      for (var look = 0; look < Look.count; look++) {
        final x = (look % _perRow) * slotSize + _pad;
        final y = (look ~/ _perRow) * slotSize + _pad;
        canvas.save();
        canvas.translate(x.toDouble(), y.toDouble());
        canvas.scale(k);
        canvas.drawPicture(art.sprites[look]);
        canvas.restore();
        rects[look * 4] = x.toDouble();
        rects[look * 4 + 1] = y.toDouble();
        rects[look * 4 + 2] = (x + px).toDouble();
        rects[look * 4 + 3] = (y + px).toDouble();
      }
      final image = recorder.endRecording().toImageSync(w, h);
      return CellAtlas._(image, px, rects);
    } on Object {
      return null;
    }
  }
}

/// Cells to draw, derived from the zoom/pan transform.
class ViewRange {
  const ViewRange(this.c0, this.c1, this.r0, this.r1, this.flat);

  final int c0;
  final int c1;
  final int r0;
  final int r1;

  /// Level of detail: cells are tiny on screen, draw flat rectangles.
  final bool flat;

  @override
  bool operator ==(Object other) =>
      other is ViewRange &&
      other.c0 == c0 &&
      other.c1 == c1 &&
      other.r0 == r0 &&
      other.r1 == r1 &&
      other.flat == flat;

  @override
  int get hashCode => Object.hash(c0, c1, r0, r1, flat);
}

/// Where the board sits inside the zoomable viewport.
class ViewWindow {
  const ViewWindow({
    required this.transform,
    required this.viewport,
    required this.origin,
  });

  /// Scene -> viewport transform (an InteractiveViewer's controller).
  final ValueListenable<Matrix4> transform;
  final Size Function() viewport;

  /// Position of the board canvas inside the scene.
  final Offset origin;

  /// Margin (in cells) around the viewport: pans smaller than this need no
  /// repaint at all, the cached layer is just moved by the compositor.
  static const int margin = 3;

  ViewRange compute({
    required double cell,
    required int cols,
    required int rows,
    required double dpr,
  }) {
    final m = transform.value;
    final s = m.getMaxScaleOnAxis();
    final t = m.getTranslation();
    final vp = viewport();
    if (s <= 0 || vp.isEmpty) return ViewRange(0, cols - 1, 0, rows - 1, false);
    final left = -t.x / s - origin.dx;
    final top = -t.y / s - origin.dy;
    final right = left + vp.width / s;
    final bottom = top + vp.height / s;
    return ViewRange(
      ((left / cell).floor() - margin).clamp(0, cols - 1),
      ((right / cell).ceil() + margin).clamp(0, cols - 1),
      ((top / cell).floor() - margin).clamp(0, rows - 1),
      ((bottom / cell).ceil() + margin).clamp(0, rows - 1),
      cell * s * dpr < 20,
    );
  }
}

ViewRange _rangeOf(
  ViewWindow? window,
  CellArt art,
  GameConfig config,
  double dpr,
) =>
    window?.compute(
      cell: art.size,
      cols: config.cols,
      rows: config.rows,
      dpr: dpr,
    ) ??
    ViewRange(0, config.cols - 1, 0, config.rows - 1, false);

/// BASE layer: every static cell, as one atlas draw call.
class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.art,
    required this.atlas,
    required this.cells,
    required this.config,
    required this.lost,
    required this.explodedIndex,
    required this.over,
    required this.anims,
    required this.window,
    required this.dpr,
    required this.onPrimary,
    required this.onFlag,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final CellArt art;
  final CellAtlas? atlas;
  final List<Cell> cells;
  final GameConfig config;
  final bool lost;
  final int? explodedIndex;
  final bool over;

  /// Cells being animated are skipped here; the overlay draws them.
  final Map<int, CellAnim> anims;
  final ViewWindow? window;
  final double dpr;
  final void Function(int index) onPrimary;
  final void Function(int index) onFlag;

  @override
  void paint(Canvas canvas, Size size) {
    final s = art.size;
    final cols = config.cols;
    final range = _rangeOf(window, art, config, dpr);

    if (range.flat) {
      final paint = Paint();
      final g = s * 0.06;
      for (var r = range.r0; r <= range.r1; r++) {
        for (var c = range.c0; c <= range.c1; c++) {
          final i = r * cols + c;
          final look = lookOf(
            cells[i],
            lost: lost,
            exploded: i == explodedIndex,
          );
          paint.color = art.flat[look];
          canvas.drawRect(
            Rect.fromLTWH(c * s + g, r * s + g, s - 2 * g, s - 2 * g),
            paint,
          );
        }
      }
      return;
    }

    final atlas = this.atlas;
    if (atlas != null) {
      final n = (range.c1 - range.c0 + 1) * (range.r1 - range.r0 + 1);
      final transforms = Float32List(n * 4);
      final rects = Float32List(n * 4);
      final scale = s / atlas.px;
      var k = 0;
      for (var r = range.r0; r <= range.r1; r++) {
        for (var c = range.c0; c <= range.c1; c++) {
          final i = r * cols + c;
          if (anims.containsKey(i)) continue;
          final look = lookOf(
            cells[i],
            lost: lost,
            exploded: i == explodedIndex,
          );
          final o = k * 4;
          transforms[o] = scale; // scos
          transforms[o + 1] = 0; // ssin
          transforms[o + 2] = c * s; // tx
          transforms[o + 3] = r * s; // ty
          rects.setRange(o, o + 4, atlas.lookRects, look * 4);
          k++;
        }
      }
      if (k > 0) {
        canvas.drawRawAtlas(
          atlas.image,
          Float32List.sublistView(transforms, 0, k * 4),
          Float32List.sublistView(rects, 0, k * 4),
          null,
          null,
          null,
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
      return;
    }

    // Fallback (no atlas): replay the cached pictures.
    for (var r = range.r0; r <= range.r1; r++) {
      for (var c = range.c0; c <= range.c1; c++) {
        final i = r * cols + c;
        if (anims.containsKey(i)) continue;
        final look = lookOf(cells[i], lost: lost, exploded: i == explodedIndex);
        canvas.save();
        canvas.translate(c * s, r * s);
        canvas.drawPicture(art.sprites[look]);
        canvas.restore();
      }
    }
  }

  /// Only inputs that change what the static cells look like.
  @override
  bool shouldRepaint(BoardPainter old) =>
      !identical(old.cells, cells) ||
      !identical(old.art, art) ||
      !identical(old.atlas, atlas) ||
      old.lost != lost ||
      old.over != over ||
      old.explodedIndex != explodedIndex ||
      old.config != config ||
      old.dpr != dpr;

  // ── accessibility: one semantics node per cell (only built when a screen
  // reader is on; skipped for huge boards) ──

  @override
  SemanticsBuilderCallback? get semanticsBuilder =>
      cells.length > 3000 ? null : _buildSemantics;

  List<CustomPainterSemantics> _buildSemantics(Size size) {
    final s = art.size;
    final out = <CustomPainterSemantics>[];
    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      final r = i ~/ config.cols;
      final c = i % config.cols;
      final wrong = lost && cell.isFlagged && !cell.isMine;
      out.add(
        CustomPainterSemantics(
          key: ValueKey<int>(i),
          rect: Rect.fromLTWH(c * s, r * s, s, s),
          properties: SemanticsProperties(
            label: 'Row ${r + 1}, column ${c + 1}, ${describeCell(cell, wrong)}',
            textDirection: TextDirection.ltr,
            button: !over && (!cell.revealed || cell.adjacent > 0),
            onTap: over ? null : () => onPrimary(i),
            onLongPress: over || cell.revealed ? null : () => onFlag(i),
          ),
        ),
      );
    }
    return out;
  }

  @override
  bool shouldRebuildSemantics(BoardPainter old) =>
      !identical(old.cells, cells) || old.lost != lost || old.over != over;
}

/// OVERLAY layer: animating cells, hover, press feedback and keyboard cursor.
/// Cheap to repaint (a handful of cells), so mouse movement never repaints the
/// base layer.
class BoardOverlayPainter extends CustomPainter {
  BoardOverlayPainter({
    required this.art,
    required this.cells,
    required this.config,
    required this.lost,
    required this.explodedIndex,
    required this.over,
    required this.anims,
    required this.clock,
    required this.pressed,
    required this.pressStartMs,
    required this.hover,
    required this.cursor,
    required this.window,
    required this.dpr,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final CellArt art;
  final List<Cell> cells;
  final GameConfig config;
  final bool lost;
  final int? explodedIndex;
  final bool over;
  final Map<int, CellAnim> anims;
  final Stopwatch clock;
  final PressedInfo? pressed;
  final int pressStartMs;
  final int? hover;
  final int? cursor;
  final ViewWindow? window;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) {
    final range = _rangeOf(window, art, config, dpr);
    if (range.flat) return; // tiny cells: no effects
    final cols = config.cols;
    final s = art.size;
    final now = clock.elapsedMilliseconds;

    bool visible(int i) {
      final c = i % cols;
      final r = i ~/ cols;
      return c >= range.c0 && c <= range.c1 && r >= range.r0 && r <= range.r1;
    }

    int lookAt(int i) =>
        lookOf(cells[i], lost: lost, exploded: i == explodedIndex);

    void at(int i, void Function() draw) {
      canvas.save();
      canvas.translate((i % cols) * s, (i ~/ cols) * s);
      draw();
      canvas.restore();
    }

    // Animating cells (the base layer skips them).
    anims.forEach((i, anim) {
      if (i >= cells.length || !visible(i)) return;
      final look = lookAt(i);
      var t = isRevealedLook(look) ? 1.0 : 0.0;
      var glyphScale = 1.0;
      final ms = (now - anim.startMs).toDouble();
      if (anim.kind == CellAnimKind.reveal) {
        t = Curves.easeOutCubic.transform((ms / 160).clamp(0.0, 1.0));
        glyphScale =
            0.4 +
            0.6 * Curves.easeOutBack.transform((ms / 220).clamp(0.0, 1.0));
      } else {
        glyphScale =
            0.4 +
            0.6 * Curves.elasticOut.transform((ms / 440).clamp(0.0, 1.0));
      }
      at(i, () => art.paintDynamic(canvas, look, t, glyphScale, null));
    });

    final h = hover;
    if (h != null &&
        !over &&
        h < cells.length &&
        visible(h) &&
        !anims.containsKey(h) &&
        lookAt(h) == Look.hidden) {
      at(h, () => art.paintHover(canvas));
    }

    final p = pressed;
    if (p != null &&
        !over &&
        p.index < cells.length &&
        visible(p.index) &&
        !anims.containsKey(p.index) &&
        !isRevealedLook(lookAt(p.index))) {
      at(p.index, () {
        art.paintPressed(canvas);
        if (p.touch) _paintRing(canvas, now);
      });
    }

    final c = cursor;
    if (c != null && c < cells.length && visible(c)) {
      at(c, () => art.paintFocus(canvas));
    }
  }

  /// Ring that fills while a finger is held: shows when a long press fires.
  void _paintRing(Canvas canvas, int now) {
    final progress =
        (now - pressStartMs) / kLongPressDelay.inMilliseconds; // 0..1+
    // Appear after the first 20 % so a quick tap shows no flicker.
    final p = ((progress - 0.2) / 0.8).clamp(0.0, 1.0);
    if (p <= 0) return;
    final s = art.size;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(s / 2, s / 2), radius: s * 0.36),
      -math.pi / 2,
      2 * math.pi * p,
      false,
      Paint()
        ..color = art.neo.accent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(2.5, s * 0.09),
    );
  }

  @override
  bool shouldRepaint(BoardOverlayPainter old) => true;
}
