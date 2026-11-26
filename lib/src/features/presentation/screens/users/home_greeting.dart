// SALUDO DEL HOME (archivo nuevo)
//
// "¡Hola, nombre!" (el mismo texto y estilo que ya tenía el Home) con la frase
// de bienvenida debajo. Ambos textos bajan de línea si no caben.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({
    super.key,
    required this.firstName,
    required this.message,
  });

  final String firstName;

  /// Frase de bienvenida (ver welcome_messages.dart).
  final String message;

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
        ),
        CustomTextWidget(
          label: message,
          fontSize: context.fontsSize.caption,
          color: context.colors.textSecondary,
        ),
      ],
    );
  }
}
