// BOTÓN "COMENZAR ACTIVIDAD" (archivo nuevo)
//
// Lleva a la pestaña Actividades con el mismo aviso que usa el toque en el
// recordatorio de ejercicio (lo atiende MainWrapper).

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';

class StartActivityButton extends StatelessWidget {
  const StartActivityButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = colors.readableOn(
      colors.secondary,
      preferred: colors.surface,
    );

    return FilledButton.icon(
      onPressed: () => openActivityRequest.value = true,
      style: FilledButton.styleFrom(
        backgroundColor: colors.secondary,
        foregroundColor: foreground,
        padding: EdgeInsets.symmetric(
          horizontal: context.spacing.lg,
          vertical: context.spacing.sm + context.spacing.xs,
        ),
      ),
      icon: FaIcon(FontAwesomeIcons.play, size: 14, color: foreground),
      label: const Text('Comenzar actividad'),
    );
  }
}
