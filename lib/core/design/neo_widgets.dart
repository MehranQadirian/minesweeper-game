import 'package:flutter/material.dart';

import 'neo_theme.dart';

/// Base Neomorphism surface: rounded, raised or inset depending on [elevation].
class NeoSurface extends StatelessWidget {
  const NeoSurface({
    super.key,
    required this.child,
    this.elevation = NeoElevation.raised,
    this.radius = NeoRadii.md,
    this.padding,
    this.shadowScale = 1,
    this.color,
  });

  final Widget child;
  final NeoElevation elevation;
  final double radius;
  final EdgeInsetsGeometry? padding;

  /// Use values < 1 for small, dense elements such as board cells.
  final double shadowScale;

  /// Overrides the fill colour (ignored for [NeoElevation.pressed]).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final neo = context.neo;
    final inset = elevation == NeoElevation.pressed;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: inset ? null : (color ?? neo.surface),
        gradient: inset
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [neo.insetDark, neo.insetLight],
              )
            : null,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: neo.shadows(elevation, scale: shadowScale),
      ),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
  }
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
    this.minSize = 44,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final String? tooltip;

  /// Renders the button inset (e.g. the active segment or an "on" toggle).
  final bool selected;
  final EdgeInsetsGeometry padding;

  /// Minimum width and height; 44 keeps touch targets comfortable.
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
            child: AnimatedContainer(
              duration: NeoMotion.fast,
              constraints: BoxConstraints(
                minWidth: widget.minSize,
                minHeight: widget.minSize,
              ),
              child: NeoSurface(
                elevation: inset ? NeoElevation.pressed : NeoElevation.raised,
                color: _hovered && !inset ? neo.surfaceHover : null,
                shadowScale: 0.6,
                padding: widget.padding,
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: _enabled ? neo.textPrimary : neo.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    child: widget.child,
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
            minSize: 44,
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
