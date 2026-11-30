// FRASES DE LA IMAGEN PARA COMPARTIR (archivo nuevo)
//
// ┌─────────────────────────────────────────────────────────────────────────┐
// │  PARA CAMBIAR LAS FRASES, EDITA SOLO LA LISTA DE ABAJO.                  │
// │                                                                         │
// │  • Una frase por línea, entre comillas y terminada en coma.             │
// │  • Cortas (unos 45 caracteres): en la imagen caben dos renglones.       │
// │  • Sin marcar género y válidas para caminata, running y ciclismo.       │
// └─────────────────────────────────────────────────────────────────────────┘
//
// Cada vez que se abre la imagen se elige una al azar.

import 'dart:math';

const List<String> shareMessages = [
  'Cada paso cuenta. ¡Sigue así!',
  'Un poco cada día logra mucho.',
  'La constancia vale más que la velocidad.',
  '¡Otro logro para tu salud!',
  'Hoy elegiste moverte. ¡Bien hecho!',
  'Tu esfuerzo de hoy suma para mañana.',
  'Moverte es cuidarte.',
  'Meta a meta se llega lejos.',
  'Tu salud te lo agradece.',
  '¡Así se hace! Nos vemos en la próxima.',
];

/// Elige una frase al azar.
String pickShareMessage(Random random) =>
    shareMessages[random.nextInt(shareMessages.length)];
