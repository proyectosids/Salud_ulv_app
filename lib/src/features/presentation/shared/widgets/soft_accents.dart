// TOQUES SUAVES DE COLOR (archivo nuevo)
//
// Piezas pequeñas que dan color sin cambiar la disposición de las pantallas.
// Todos los tonos salen de la paleta elegida (ver AppColors.softFill y demás).

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

/// Icono dentro de un círculo pastel.
class SoftIcon extends StatelessWidget {
  const SoftIcon(this.icon, {super.key, this.fill, this.size = 40});

  final IconData icon;

  /// Por defecto, AppColors.softFill.
  final Color? fill;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill ?? colors.softFill,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.55, color: colors.onSoftFill),
    );
  }
}

/// Línea de color bajo una barra de título (`AppBar.shape`).
ShapeBorder softAppBarLine(BuildContext context) =>
    Border(bottom: BorderSide(color: context.colors.onPrimary, width: 3));
