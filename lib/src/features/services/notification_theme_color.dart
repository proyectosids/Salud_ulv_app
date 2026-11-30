// COLOR DE LAS NOTIFICACIONES (archivo nuevo).
//
// El color de acento de la paleta elegida en Perfil > Apariencia. Solo Android
// permite dar color a una notificación. Lee de nuevo las preferencias porque
// también lo usa el servicio en segundo plano, que tiene su propia copia.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Color> loadNotificationColor() async {
  try {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    return AppPalette.fromId(
      preferences.getString(palettePreferencesKey),
    ).light.secondary;
  } catch (error) {
    debugPrint('No se pudo leer la paleta para la notificación: $error');
    return AppPalette.original.light.secondary;
  }
}
