// SALUDO DEL HOME (archivo nuevo)
//
// "¡Hola, nombre!" (el mismo texto y estilo que ya tenía el Home) con la frase
// de bienvenida debajo. Ambos textos bajan de línea si no caben.
//
// CAMBIO (encabezado con degradado): colores opcionales para los textos y la
// línea, porque en el Home van sobre BrandHeader.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({
    super.key,
    required this.firstName,
    required this.message,
    this.color,
    this.accentColor,
  });

  final String firstName;

  /// Frase de bienvenida (ver welcome_messages.dart).
  final String message;

  /// Color de los dos textos. Por defecto, los del tema.
  final Color? color;

  /// Color de la línea bajo el saludo.
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextWidget(
          label: '¡Hola, $firstName!',
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w700,
          color: color,
        ),
        // CAMBIO (toques suaves): línea corta de color bajo el saludo.
        Container(
          width: 56,
          height: 4,
          margin: const EdgeInsets.only(top: 2, bottom: 4),
          decoration: BoxDecoration(
            color: accentColor ?? context.colors.onPrimary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        CustomTextWidget(
          label: message,
          fontSize: context.fontsSize.caption,
          color: color ?? context.colors.textSecondary,
        ),
      ],
    );
  }
}
