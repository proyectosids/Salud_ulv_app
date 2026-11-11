import 'package:flutter/material.dart';

enum ShadowSize { xs, sm, md, lg, xl, xxl }

@immutable
class AppShadows extends ThemeExtension<AppShadows> {
  const AppShadows({
    this.color = defaultColor,
    this.magnitude = 5,
    this.opacity = 35,
  });

  /// Color neutral para las sombras.
  static const Color defaultColor = Color(0xFF757575);

  final Color color;
  final double magnitude;
  final int opacity;

  static const standard = AppShadows(
    color: Color(0xFF757575),
    magnitude: 5,
    opacity: 35,
  );

  static const dark = AppShadows(
    color: Color(0xFF000000),
    magnitude: 5,
    opacity: 55,
  );

  static const Map<ShadowSize, ({double blur, double offset})> _scale = {
    ShadowSize.xs: (blur: 2, offset: 0.3),
    ShadowSize.sm: (blur: 3, offset: 0.5),
    ShadowSize.md: (blur: 4, offset: 0.8),
    ShadowSize.lg: (blur: 5, offset: 1.2),
    ShadowSize.xl: (blur: 7, offset: 1.8),
    ShadowSize.xxl: (blur: 9, offset: 2.5),
  };

  List<BoxShadow> of(ShadowSize size, {Color? color}) {
    final s = _scale[size]!;
    final shadowColor = color ?? this.color;

    return [
      // Sombra principal, suave y difuminada.
      BoxShadow(
        color: shadowColor.withValues(
          alpha: (opacity / 255).clamp(0.0, 1.0),
        ),
        blurRadius: magnitude * s.blur,
        spreadRadius: 0,
        offset: Offset(0, magnitude * s.offset),
      ),

      // Segunda capa para dar profundidad sin endurecer la sombra.
      BoxShadow(
        color: shadowColor.withValues(
          alpha: (opacity / 255 * 0.35).clamp(0.0, 1.0),
        ),
        blurRadius: magnitude * s.blur * 1.8,
        spreadRadius: -1,
        offset: Offset(0, magnitude * s.offset * 0.5),
      ),
    ];
  }

  List<BoxShadow> xs({Color? color}) =>
      of(ShadowSize.xs, color: color);

  List<BoxShadow> sm({Color? color}) =>
      of(ShadowSize.sm, color: color);

  List<BoxShadow> md({Color? color}) =>
      of(ShadowSize.md, color: color);

  List<BoxShadow> lg({Color? color}) =>
      of(ShadowSize.lg, color: color);

  List<BoxShadow> xl({Color? color}) =>
      of(ShadowSize.xl, color: color);

  List<BoxShadow> xxl({Color? color}) =>
      of(ShadowSize.xxl, color: color);

  @override
  AppShadows copyWith({
    Color? color,
    double? magnitude,
    int? opacity,
  }) {
    return AppShadows(
      color: color ?? this.color,
      magnitude: magnitude ?? this.magnitude,
      opacity: opacity ?? this.opacity,
    );
  }

  @override
  AppShadows lerp(covariant AppShadows? other, double t) {
    if (other == null) return this;

    return AppShadows(
      color: Color.lerp(color, other.color, t) ?? color,
      magnitude: magnitude + (other.magnitude - magnitude) * t,
      opacity: (opacity + (other.opacity - opacity) * t).round(),
    );
  }
}

extension AppShadowsContext on BuildContext {
  AppShadows get shadows {
    return Theme.of(this).extension<AppShadows>() ??
        AppShadows.standard;
  }
}