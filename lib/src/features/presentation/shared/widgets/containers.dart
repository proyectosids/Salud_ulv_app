import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';


class BackgroundContainer extends StatelessWidget {
  const BackgroundContainer({
    super.key,
    required this.child,

    // --- Modo gradiente ---
    this.useGradient = false,
    this.gradientColors,
    this.stops,
    this.begin = Alignment.topCenter,
    this.end = Alignment.bottomCenter,

    // --- Modo color sólido ---
    this.color,

    // --- Tamaño y estilo ---
    this.pHeight,
    this.pWidth,
    this.internalPadding,
    this.expand = false,
    this.expandHorizontal = false,
    this.expandVertical = false,
    this.decorated = true,

    // --- Efecto Glass ---
    this.glassEffect = false,
    this.blur = 22,
    this.glassOpacity = 0.18,
    this.glassBorderOpacity = 0.35,
  });

  final Widget child;

  final bool useGradient;
  final List<Color>? gradientColors;
  final List<double>? stops;
  final AlignmentGeometry begin;
  final AlignmentGeometry end;

  final Color? color;

  final double? pHeight;
  final double? pWidth;
  final double? internalPadding;

  final bool expand;
  final bool expandHorizontal;
  final bool expandVertical;
  final bool decorated;

  /// Activa el efecto Glassmorphism.
  final bool glassEffect;

  /// Intensidad del desenfoque del fondo.
  final double blur;

  /// Opacidad de la capa de cristal.
  final double glassOpacity;

  /// Intensidad del borde brillante.
  final double glassBorderOpacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    final radius = BorderRadius.circular(spacing.radiusLg);

    final baseColors = gradientColors ??
        [
          colors.background,
          colors.background,
          colors.background,
        ];

    // Conserva los colores del gradiente y añade transparencia.
    final gradient = useGradient
        ? LinearGradient(
            begin: begin,
            end: end,
            colors: glassEffect
                ? baseColors
                    .map(
                      (c) => c.withValues(alpha: glassOpacity),
                    )
                    .toList()
                : baseColors,
            stops: stops,
          )
        : null;

    final decoration = BoxDecoration(
      color: useGradient
          ? null
          : glassEffect
              ? (color ?? colors.surface)
                  .withValues(alpha: glassOpacity)
              : (color ?? colors.surface),
      gradient: gradient,
      borderRadius: decorated ? radius : null,
      border: decorated
          ? Border.all(
              color: glassEffect
                  ? Colors.white.withValues(
                      alpha: glassBorderOpacity,
                    )
                  : colors.border,
              width: glassEffect ? 1.2 : 1,
            )
          : null,
      boxShadow: decorated
          ? glassEffect
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 24,
                    spreadRadius: -4,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.08),
                    blurRadius: 8,
                    spreadRadius: -2,
                    offset: const Offset(0, -2),
                  ),
                ]
              : context.shadows.xs()
          : null,
    );

    final container = Container(
      constraints: expand
          ? null
          : BoxConstraints(
              minHeight: pHeight ?? 250,
            ),
      width: (expand || expandHorizontal)
          ? double.infinity
          : (pWidth ?? double.infinity),
      height: (expand || expandVertical)
          ? double.infinity
          : null,
      padding: EdgeInsets.all(
        decorated
            ? (internalPadding ?? spacing.md)
            : (internalPadding ?? 0),
      ),
      decoration: decoration,
      child: child,
    );

    Widget content;

    if (glassEffect) {
      content = ClipRRect(
        borderRadius: decorated ? radius : BorderRadius.zero,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: blur,
            sigmaY: blur,
          ),
          child: Stack(
            children: [
              // Fondo de cristal.
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.13),
                        Colors.white.withValues(alpha: 0.03),
                        Colors.white.withValues(alpha: 0.07),
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),

              // Contenido original y sus colores.
              container,

              // Reflejo brillante en el borde superior.
              if (decorated)
                Positioned(
                  top: 0,
                  left: 1,
                  right: 1,
                  height: 1,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.05),
                            Colors.white.withValues(alpha: 0.75),
                            Colors.white.withValues(alpha: 0.05),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    } else {
      content = container;
    }

    return expand
        ? SizedBox.expand(child: content)
        : SizedBox(
            width: expandHorizontal ? double.infinity : null,
            height: expandVertical ? double.infinity : null,
            child: content,
          );
  }
}