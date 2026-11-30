// FONDOS PREDETERMINADOS DE LA IMAGEN PARA COMPARTIR (archivo nuevo)
//
// Fotos de assets/images/shareAct/ (la carpeta está registrada en
// pubspec.yaml). Para agregar o quitar un fondo: copia o borra el archivo y
// actualiza esta lista. Se elige uno al azar cuando la persona no pone su foto.

import 'dart:math';

const String _folder = 'assets/images/shareAct';

const List<String> shareBackgrounds = [
  '$_folder/agujas_lluvia.webp',
  '$_folder/atardecer_montanas.webp',
  '$_folder/ave_nubes.webp',
  '$_folder/carretera.webp',
  '$_folder/cerro_nubes.webp',
  '$_folder/hojas.webp',
  '$_folder/malla_atardecer.webp',
  '$_folder/palmera.webp',
  '$_folder/pinos.webp',
  '$_folder/rama_seca.webp',
];

/// Elige un fondo al azar.
String pickShareBackground(Random random) =>
    shareBackgrounds[random.nextInt(shareBackgrounds.length)];
