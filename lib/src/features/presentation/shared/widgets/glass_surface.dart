import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

// Fondo de cristal (archivo nuevo).
//
// Es el fondo translúcido de las tarjetas y botones que flotan sobre el mapa en
// la pantalla de tracking (tarjeta de métricas, menú de ejercicio, panel de
// controles y botones del mapa). Antes vivía como `_GlassSurface` dentro de
// exercise_traker_widgets.dart.

// ╔══════════════════════════════════════════════════════════════════╗
// ║  AJUSTES DEL EFECTO CRISTAL — cambia estos dos valores           ║
// ║  y se actualizan TODAS las tarjetas y botones de cristal.        ║
// ╚══════════════════════════════════════════════════════════════════╝

/// Opacidad del fondo: 0 = totalmente transparente, 1 = sólido.
///
/// Más bajo se ve más el mapa a través de la tarjeta, pero el texto puede
/// leerse peor sobre mapas muy claros u oscuros (satélite, por ejemplo).
/// El fondo es un degradado: esquina superior izquierda +[glassGradientSpread]
/// y la inferior derecha −[glassGradientSpread] alrededor de este valor.
const double kGlassOpacity = 0.45;

/// Desenfoque del mapa que queda detrás, en píxeles. 0 = sin desenfoque.
const double kGlassBlur = 18;

/// Cuánto más claro (arriba a la izquierda) y más transparente (abajo a la
/// derecha) es el degradado respecto de [kGlassOpacity]; da el brillo de
/// cristal. 0 = fondo liso.
const double glassGradientSpread = 0.12;

/// Superficie de cristal: fondo translúcido con degradado, desenfoque de lo que
/// hay detrás, borde de luz y sombra por fuera.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 24,
    this.opacity = kGlassOpacity,
    this.blur = kGlassBlur,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Por defecto [kGlassOpacity]; solo se pasa para un caso especial.
  final double opacity;

  /// Por defecto [kGlassBlur]; solo se pasa para un caso especial.
  final double blur;

  /// false = sin sombra (p. ej. si ya la da quien lo contiene).
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(radius);

    double alpha(double value) => value.clamp(0.0, 1.0);

    final glass = ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colors.surface.withValues(
                  alpha: alpha(opacity + glassGradientSpread),
                ),
                colors.surface.withValues(
                  alpha: alpha(opacity - glassGradientSpread),
                ),
              ],
            ),
            // CAMBIO (toques suaves): borde teñido con la paleta (antes
            // blanco).
            border: Border.all(
              color: colors.onPrimary.withValues(alpha: isDark ? 0.7 : 0.6),
              width: 1.2,
            ),
          ),
          child: child,
        ),
      ),
    );

    if (!shadow) return glass;

    // La sombra se dibuja SOLO por fuera del contorno. Si pasara por debajo,
    // con un fondo tan translúcido se vería a través como una mancha gris.
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ClipPath(
              clipper: _OutsideRRectClipper(borderRadius),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  boxShadow: context.shadows.md(),
                ),
              ),
            ),
          ),
        ),
        glass,
      ],
    );
  }
}

/// Recorte que deja pasar todo MENOS el interior del rectángulo redondeado.
class _OutsideRRectClipper extends CustomClipper<Path> {
  const _OutsideRRectClipper(this.borderRadius);

  final BorderRadius borderRadius;

  // Margen suficiente para la sombra más grande del tema.
  static const double _bleed = 80;

  @override
  Path getClip(Size size) {
    final outer = Path()
      ..addRect(
        Rect.fromLTRB(-_bleed, -_bleed, size.width + _bleed, size.height + _bleed),
      );
    final inner = Path()..addRRect(borderRadius.toRRect(Offset.zero & size));
    return Path.combine(PathOperation.difference, outer, inner);
  }

  @override
  bool shouldReclip(_OutsideRRectClipper oldClipper) =>
      oldClipper.borderRadius != borderRadius;
}
