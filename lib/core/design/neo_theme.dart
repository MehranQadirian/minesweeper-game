import 'package:flutter/material.dart';

/// Surface elevations of the Neomorphism system.
///
/// * [flat]     – no shadow, same plane as the background.
/// * [raised]   – extruded from the background (light top-left, dark bottom-right).
/// * [pressed]  – inset into the background (drawn with a gradient, because
///                Flutter's [BoxShadow] has no inset mode).
/// * [floating] – a larger raised surface used for panels and dialogs.
enum NeoElevation { flat, raised, pressed, floating }

/// Spacing scale.
abstract final class NeoSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

/// Corner radii.
abstract final class NeoRadii {
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 22;
}

/// Motion tokens. Animations stay short and never block input.
abstract final class NeoMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration medium = Duration(milliseconds: 220);
  static const Curve curve = Curves.easeOutCubic;

  /// Zero when the user asked the OS to reduce motion.
  static Duration adapt(BuildContext context, Duration d) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? Duration.zero
      : d;
}

/// Central colour and shadow tokens. One light source: top-left.
@immutable
class NeoTheme extends ThemeExtension<NeoTheme> {
  const NeoTheme({
    required this.brightness,
    required this.surface,
    required this.surfaceHover,
    required this.highlight,
    required this.shadow,
    required this.insetFill,
    required this.insetDark,
    required this.insetLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.danger,
    required this.success,
    required this.numberColors,
    this.glass = false,
  });

  final Brightness brightness;

  /// Base colour of the whole UI.
  final Color surface;
  final Color surfaceHover;

  /// Light-side shadow colour (towards the light source).
  final Color highlight;

  /// Dark-side shadow colour.
  final Color shadow;

  /// Fill of a pressed-in (inset) surface: clearly darker than [surface] so
  /// "pushed in" and "sticking out" can never be confused.
  final Color insetFill;

  /// Inner shadow colours of an inset surface (dark = top-left, light = bottom-right).
  final Color insetDark;
  final Color insetLight;

  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color danger;
  final Color success;

  /// Colours for the digits 1..8 (index 0 = digit 1). All >= 4.5:1 on [surface].
  final List<Color> numberColors;

  /// Neomorphism + glassmorphism hybrid: translucent frosted surfaces with a
  /// bright rim over a soft colour backdrop (see `NeoBackdrop`).
  final bool glass;

  /// Glass variants are built once so theme identity (and the cached cell
  /// sprites keyed on it) stays stable.
  static final NeoTheme lightGlass = light.withGlass();
  static final NeoTheme darkGlass = dark.withGlass();

  NeoTheme withGlass() => NeoTheme(
    brightness: brightness,
    surface: surface,
    surfaceHover: surfaceHover,
    highlight: highlight,
    shadow: shadow,
    insetFill: insetFill,
    insetDark: insetDark,
    insetLight: insetLight,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    accent: accent,
    danger: danger,
    success: success,
    numberColors: numberColors,
    glass: true,
  );

  /// Palette rules (eye comfort): no pure white and no pure black; the
  /// highlight is only a few steps lighter than the surface and the shadow only
  /// a few steps darker, so the relief is visible without glare. Contrast
  /// ratios (WCAG, measured with a script): text >= 11:1, secondary text >= 6:1,
  /// accent / success / danger >= 4.9:1, digits 1-8 >= 4.7:1 on [insetFill].
  static const NeoTheme light = NeoTheme(
    brightness: Brightness.light,
    surface: Color(0xFFDDE2EA),
    surfaceHover: Color(0xFFE5E9F0),
    highlight: Color(0xFFF1F4F9),
    shadow: Color(0xFFABB5C5),
    insetFill: Color(0xFFCBD2DD),
    insetDark: Color(0xFF8E9AAF),
    insetLight: Color(0xFFF1F4F9),
    textPrimary: Color(0xFF1E2633),
    textSecondary: Color(0xFF445064),
    accent: Color(0xFF2250C8),
    danger: Color(0xFFA61E17),
    success: Color(0xFF146C32),
    numberColors: [
      Color(0xFF1A44BA), // 1
      Color(0xFF166534), // 2
      Color(0xFFA61B1B), // 3
      Color(0xFF312E81), // 4
      Color(0xFF7C2D12), // 5
      Color(0xFF115E59), // 6
      Color(0xFF1F2937), // 7
      Color(0xFF475569), // 8
    ],
  );

  static const NeoTheme dark = NeoTheme(
    brightness: Brightness.dark,
    surface: Color(0xFF2A2F38),
    surfaceHover: Color(0xFF323843),
    highlight: Color(0xFF3A414D),
    shadow: Color(0xFF181B20),
    insetFill: Color(0xFF1D2128),
    insetDark: Color(0xFF101318),
    insetLight: Color(0xFF38404C),
    textPrimary: Color(0xFFEEF1F6),
    textSecondary: Color(0xFFB7C0CE),
    accent: Color(0xFF8BAEFF),
    danger: Color(0xFFFF8A84),
    success: Color(0xFF78D894),
    numberColors: [
      Color(0xFF8BAEFF), // 1
      Color(0xFF78D894), // 2
      Color(0xFFFF8A84), // 3
      Color(0xFFB4BEFF), // 4
      Color(0xFFFFA98A), // 5
      Color(0xFF63DCCB), // 6
      Color(0xFFEEF1F6), // 7
      Color(0xFFB7C0CE), // 8
    ],
  );

  /// Shadow stack for an [elevation]. [scale] shrinks shadows for dense UI
  /// (the board cells) to keep legibility and paint cost low.
  /// [fade] (0..1) scales the opacity, used while a surface animates to inset.
  List<BoxShadow> shadows(
    NeoElevation elevation, {
    double scale = 1,
    double fade = 1,
  }) {
    switch (elevation) {
      case NeoElevation.flat:
      case NeoElevation.pressed:
        return const [];
      case NeoElevation.raised:
        return _stack(offset: 4 * scale, blur: 9 * scale, fade: fade);
      case NeoElevation.floating:
        return _stack(offset: 8 * scale, blur: 20 * scale, fade: fade);
    }
  }

  /// Blur-free approximation of [shadows]: a few stacked offset shapes with low
  /// alpha. Far cheaper to rasterise than a Gaussian blur.
  List<BoxShadow> layeredShadows(
    NeoElevation elevation, {
    double scale = 1,
    double fade = 1,
  }) {
    if (elevation == NeoElevation.flat || elevation == NeoElevation.pressed) {
      return const [];
    }
    final offset = (elevation == NeoElevation.floating ? 8.0 : 4.0) * scale;
    const layers = 4;
    return [
      for (var i = 1; i <= layers; i++) ...[
        BoxShadow(
          color: shadow.withValues(alpha: shadow.a * 0.16 * fade),
          offset: Offset(offset * i / layers, offset * i / layers),
        ),
        BoxShadow(
          color: highlight.withValues(alpha: highlight.a * 0.22 * fade),
          offset: Offset(-offset * i / layers, -offset * i / layers),
        ),
      ],
    ];
  }

  List<BoxShadow> _stack({
    required double offset,
    required double blur,
    required double fade,
  }) => [
    BoxShadow(
      color: shadow.withValues(alpha: shadow.a * fade),
      offset: Offset(offset, offset),
      blurRadius: blur,
    ),
    BoxShadow(
      color: highlight.withValues(alpha: highlight.a * fade),
      offset: Offset(-offset, -offset),
      blurRadius: blur,
    ),
  ];

  @override
  NeoTheme copyWith({Color? surface, Color? accent}) => NeoTheme(
    brightness: brightness,
    surface: surface ?? this.surface,
    surfaceHover: surfaceHover,
    highlight: highlight,
    shadow: shadow,
    insetFill: insetFill,
    insetDark: insetDark,
    insetLight: insetLight,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    accent: accent ?? this.accent,
    danger: danger,
    success: success,
    numberColors: numberColors,
    glass: glass,
  );

  @override
  NeoTheme lerp(ThemeExtension<NeoTheme>? other, double t) =>
      other is NeoTheme && t >= 0.5 ? other : this;
}

extension NeoContext on BuildContext {
  NeoTheme get neo => Theme.of(this).extension<NeoTheme>()!;
}

/// Builds the app [ThemeData] around a [NeoTheme].
ThemeData buildNeoThemeData(NeoTheme neo) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: neo.brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: neo.accent,
      brightness: neo.brightness,
      surface: neo.surface,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: neo.glass ? Colors.transparent : neo.surface,
    extensions: [neo],
    textTheme: base.textTheme.apply(
      bodyColor: neo.textPrimary,
      displayColor: neo.textPrimary,
    ),
    dialogTheme: DialogThemeData(backgroundColor: neo.surface),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: neo.textPrimary,
        borderRadius: BorderRadius.circular(NeoRadii.sm),
      ),
      textStyle: TextStyle(color: neo.surface, fontSize: 12),
    ),
  );
}
