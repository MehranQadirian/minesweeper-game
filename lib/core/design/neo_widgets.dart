import 'package:flutter/material.dart';

import 'neo_theme.dart';

/// Base Neomorphism surface: rounded, raised or inset depending on [elevation].
///
/// Raised surfaces get a soft convex gradient plus a light/dark shadow pair;
/// inset surfaces are *really* inset: a darker fill with inner shadows (dark on
/// the top-left edge, light on the bottom-right edge, matching the light source).
/// Changing the elevation animates smoothly between the two.
class NeoSurface extends StatelessWidget {
  const NeoSurface({
    super.key,
    required this.child,
    this.elevation = NeoElevation.raised,
    this.radius = NeoRadii.md,
    this.padding,
    this.shadowScale = 1,
    this.color,
    this.depth,
    this.softShadows = true,
  });

  final Widget child;
  final NeoElevation elevation;
  final double radius;
  final EdgeInsetsGeometry? padding;

  /// Use values < 1 for small, dense elements such as board cells.
  final double shadowScale;

  /// Overrides the base fill colour (for raised) and the inset fill (for pressed).
  final Color? color;

  /// Optional explicit depth, 0 = raised ... 1 = fully inset. Lets a cell show
  /// a half-pressed state while a finger is on it.
  final double? depth;

  /// false: draw the shadows as a few stacked, offset, blur-free shapes. Use it
  /// for big surfaces that are zoomed / animated, where a Gaussian blur costs
  /// a lot every frame.
  final bool softShadows;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    final target = depth ?? (elevation == NeoElevation.pressed ? 1.0 : 0.0);
    final base = elevation == NeoElevation.pressed
        ? NeoElevation.raised
        : elevation;
    final inner = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    final insetDepth = (3.5 * shadowScale).clamp(1.2, 6.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target),
      duration: NeoMotion.adapt(context, NeoMotion.fast),
      curve: NeoMotion.curve,
      child: inner,
      builder: (context, t, child) {
        final fill = color ?? neo.surface;
        final insetColor = color ?? neo.insetFill;
        final top = Color.lerp(
          Color.lerp(fill, neo.highlight, 0.35),
          insetColor,
          t,
        )!;
        final bottom = Color.lerp(
          Color.lerp(fill, neo.shadow, 0.12),
          insetColor,
          t,
        )!;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, bottom],
            ),
            borderRadius: BorderRadius.circular(radius),
            boxShadow: softShadows
                ? neo.shadows(base, scale: shadowScale, fade: 1 - t)
                : neo.layeredShadows(base, scale: shadowScale, fade: 1 - t),
          ),
          child: CustomPaint(
            painter: t > 0
                ? _InsetPainter(
                    t: t,
                    radius: radius,
                    depth: insetDepth,
                    dark: neo.insetDark,
                    light: neo.insetLight,
                  )
                : null,
            child: child,
          ),
        );
      },
    );
  }
}

/// Paints inner shadows (Flutter's [BoxShadow] has no inset mode).
class _InsetPainter extends CustomPainter {
  const _InsetPainter({
    required this.t,
    required this.radius,
    required this.depth,
    required this.dark,
    required this.light,
  });

  final double t;
  final double radius;
  final double depth;
  final Color dark;
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final sigma = depth * 0.6;
    canvas.save();
    canvas.clipRRect(rrect);
    void inner(Color c, Offset shift) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect.inflate(depth * 4 + 8))
        ..addRRect(rrect.shift(shift));
      canvas.drawPath(
        path,
        Paint()
          ..color = c.withValues(alpha: c.a * t)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma),
      );
    }

    inner(dark, Offset(depth, depth));
    inner(light, Offset(-depth, -depth));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InsetPainter old) =>
      old.t != t ||
      old.radius != radius ||
      old.depth != depth ||
      old.dark != dark ||
      old.light != light;
}

/// Tappable Neomorphism button with hover, focus and pressed feedback.
///
/// Keyboard: Enter/Space activate it (via [ActivateIntent]).
class NeoButton extends StatefulWidget {
  const NeoButton({
    super.key,
    required this.child,
    required this.onPressed,
    required this.semanticLabel,
    this.tooltip,
    this.selected = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: NeoSpacing.md,
      vertical: NeoSpacing.sm,
    ),
    this.minSize = 48,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final String? tooltip;

  /// Renders the button inset (e.g. the active segment or an "on" toggle).
  final bool selected;
  final EdgeInsetsGeometry padding;

  /// Minimum width and height; 48 dp is the Material touch-target size.
  final double minSize;

  @override
  State<NeoButton> createState() => _NeoButtonState();
}

class _NeoButtonState extends State<NeoButton> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    final inset = _pressed || widget.selected;

    Widget button = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: Semantics(
          button: true,
          enabled: _enabled,
          selected: widget.selected,
          label: widget.semanticLabel,
          excludeSemantics: true,
          onTap: widget.onPressed,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NeoRadii.md),
              border: _focused ? Border.all(color: neo.accent, width: 2) : null,
            ),
            child: AnimatedScale(
              scale: _pressed ? 0.95 : 1,
              duration: NeoMotion.adapt(context, NeoMotion.fast),
              curve: NeoMotion.curve,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: widget.minSize,
                  minHeight: widget.minSize,
                ),
                child: NeoSurface(
                  elevation: inset ? NeoElevation.pressed : NeoElevation.raised,
                  color: _hovered && !inset ? neo.surfaceHover : null,
                  shadowScale: 0.7,
                  padding: widget.padding,
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        color: _enabled ? neo.textPrimary : neo.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      child: IconTheme.merge(
                        data: IconThemeData(
                          color: _enabled ? neo.textPrimary : neo.textSecondary,
                        ),
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(
        message: widget.tooltip!,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return button;
  }
}

/// One option of a [NeoSegmented] control.
class NeoSegment<T> {
  const NeoSegment({required this.value, required this.label});
  final T value;
  final String label;
}

/// Single-choice segmented control built from [NeoButton]s.
class NeoSegmented<T> extends StatelessWidget {
  const NeoSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<NeoSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: NeoSpacing.sm,
      runSpacing: NeoSpacing.sm,
      children: [
        for (final s in segments)
          NeoButton(
            selected: s.value == value,
            semanticLabel: s.label,
            onPressed: () => onChanged(s.value),
            child: Text(s.label),
          ),
      ],
    );
  }
}

/// Labelled on/off switch.
class NeoToggle extends StatelessWidget {
  const NeoToggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: neo.textPrimary)),
        ),
        Semantics(
          toggled: value,
          label: label,
          excludeSemantics: true,
          onTap: () => onChanged(!value),
          child: NeoButton(
            selected: value,
            semanticLabel: '$label: ${value ? 'on' : 'off'}',
            onPressed: () => onChanged(!value),
            child: Text(value ? 'On' : 'Off'),
          ),
        ),
      ],
    );
  }
}

/// Numeric stepper with minus/plus buttons.
class NeoStepper extends StatelessWidget {
  const NeoStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: neo.textPrimary)),
        ),
        NeoButton(
          semanticLabel: 'Decrease $label',
          onPressed: value > min ? () => onChanged(value - 1) : null,
          child: const Icon(Icons.remove, size: 20),
        ),
        SizedBox(
          width: 48,
          child: Semantics(
            label: '$label $value',
            excludeSemantics: true,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: neo.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
        ),
        NeoButton(
          semanticLabel: 'Increase $label',
          onPressed: value < max ? () => onChanged(value + 1) : null,
          child: const Icon(Icons.add, size: 20),
        ),
      ],
    );
  }
}

/// Inset "LCD" read-out used for the mine counter and the timer.
class NeoDisplay extends StatelessWidget {
  const NeoDisplay({
    super.key,
    required this.text,
    required this.semanticLabel,
  });

  final String text;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: NeoSurface(
        elevation: NeoElevation.pressed,
        radius: NeoRadii.sm,
        padding: const EdgeInsets.symmetric(
          horizontal: NeoSpacing.md,
          vertical: NeoSpacing.sm,
        ),
        child: Text(
          text,
          style: TextStyle(
            color: neo.danger,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
