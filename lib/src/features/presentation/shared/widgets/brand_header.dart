// ENCABEZADO CON DEGRADADO Y LOGO (archivo nuevo)
//
// Fondo en degradado con tres colores de la paleta elegida, el logo de la app
// en silueta blanca, grande y recortado hacia la derecha, y una curva suave
// abajo. [BrandBackground] es ese fondo (lo usa también la tarjeta de Perfil);
// [BrandHeader] es el encabezado de pantalla: cubre la barra de estado, así que
// la pantalla que lo use no debe dejar área segura arriba.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

/// Color de texto e iconos sobre [BrandBackground]: claro en los dos temas.
Color brandHeaderForeground(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? context.colors.textPrimary
    : context.colors.textAlt;

/// Degradado y silueta del logo, con la curva abajo. Ocupa lo que le dé su
/// padre o, si el alto es libre, el de [child].
class BrandBackground extends StatelessWidget {
  const BrandBackground({super.key, this.child});

  static const String logoAsset = 'assets/logos/logoV2.png';

  /// Alto de la curva inferior.
  static const double curveDepth = 14;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);

    final gradient = isDark
        ? [
            Color.lerp(colors.background, colors.primary, 0.45)!,
            colors.primary,
            colors.onPrimary,
          ]
        : [colors.tertiary, colors.secondary, colors.onPrimary];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final logoSize = math.min(width * 0.8, 320.0);
        final curve = Radius.elliptical(width / 2, curveDepth);

        return ClipRRect(
          borderRadius: BorderRadius.only(
            bottomLeft: curve,
            bottomRight: curve,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient,
                stops: const [0, 0.55, 1],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -logoSize * 0.4,
                  top: -logoSize * 0.15,
                  width: logoSize,
                  height: logoSize,
                  child: ExcludeSemantics(
                    child: Image.asset(
                      logoAsset,
                      // Silueta de un solo color, sin los del logo.
                      color: brandHeaderForeground(
                        context,
                      ).withValues(alpha: 0.22),
                      colorBlendMode: BlendMode.srcIn,
                      cacheWidth: (logoSize * pixelRatio).round(),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                ?child,
              ],
            ),
          ),
        );
      },
    );
  }
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final safe = MediaQuery.paddingOf(context);

    // La barra de estado queda sobre el degradado: iconos claros.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: BrandBackground(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            safe.left + spacing.md,
            safe.top + spacing.md,
            safe.right + spacing.md,
            spacing.xl,
          ),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}
