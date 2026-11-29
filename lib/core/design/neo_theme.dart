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
  static const Duration fast = Duration(milliseconds: 110);
  static const Duration medium = Duration(milliseconds: 200);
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
    required this.insetDark,
    required this.insetLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.danger,
    required this.success,
    required this.numberColors,
  });

  final Brightness brightness;

  /// Base colour of the whole UI.
  final Color surface;
  final Color surfaceHover;

  /// Light-side shadow colour (towards the light source).
  final Color highlight;

  /// Dark-side shadow colour.
  final Color shadow;
  final Color insetDark;
  final Color insetLight;

  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color danger;
  final Color success;

  /// Colours for the digits 1..8 (index 0 = digit 1). All >= 4.5:1 on [surface].
  final List<Color> numberColors;

  static const NeoTheme light = NeoTheme(
    brightness: Brightness.light,
    surface: Color(0xFFE0E5EC),
    surfaceHover: Color(0xFFEBEFF5),
    highlight: Color(0xFFFFFFFF),
    shadow: Color(0xFFA3B1C6),
    insetDark: Color(0xFFCDD3DD),
    insetLight: Color(0xFFE9EDF3),
    textPrimary: Color(0xFF263040),
    textSecondary: Color(0xFF4A5568),
    accent: Color(0xFF2B5BD7),
    danger: Color(0xFFC62828),
    success: Color(0xFF1B7F3A),
    numberColors: [
      Color(0xFF1F4FD8), // 1
      Color(0xFF1B7F2A), // 2
      Color(0xFFC62828), // 3
      Color(0xFF1A237E), // 4
      Color(0xFF8B1A1A), // 5
      Color(0xFF00695C), // 6
      Color(0xFF212121), // 7
      Color(0xFF55606E), // 8
    ],
  );

  static const NeoTheme dark = NeoTheme(
    brightness: Brightness.dark,
    surface: Color(0xFF2B3038),
    surfaceHover: Color(0xFF353B45),
    highlight: Color(0xFF3A414C),
    shadow: Color(0xFF1B1E23),
    insetDark: Color(0xFF22262C),
    insetLight: Color(0xFF30363E),
    textPrimary: Color(0xFFE8ECF2),
    textSecondary: Color(0xFFB4BDCB),
    accent: Color(0xFF7FA4FF),
    danger: Color(0xFFFF7A7A),
    success: Color(0xFF6FD08C),
    numberColors: [
      Color(0xFF7FA4FF), // 1
      Color(0xFF6FD08C), // 2
      Color(0xFFFF7A7A), // 3
      Color(0xFFA9B4FF), // 4
      Color(0xFFFF9E80), // 5
      Color(0xFF5FD6C6), // 6
      Color(0xFFE8ECF2), // 7
      Color(0xFFB4BDCB), // 8
    ],
  );

  /// Shadow stack for an [elevation]. [scale] shrinks shadows for dense UI
  /// (the board cells) to keep legibility and paint cost low.
  List<BoxShadow> shadows(NeoElevation elevation, {double scale = 1}) {
    switch (elevation) {
      case NeoElevation.flat:
      case NeoElevation.pressed:
        return const [];
      case NeoElevation.raised:
        return _stack(offset: 4 * scale, blur: 10 * scale);
      case NeoElevation.floating:
        return _stack(offset: 8 * scale, blur: 22 * scale);
    }
  }

  List<BoxShadow> _stack({required double offset, required double blur}) => [
    BoxShadow(color: shadow, offset: Offset(offset, offset), blurRadius: blur),
    BoxShadow(
      color: highlight,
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
    insetDark: insetDark,
    insetLight: insetLight,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    accent: accent ?? this.accent,
    danger: danger,
    success: success,
    numberColors: numberColors,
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
    scaffoldBackgroundColor: neo.surface,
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
