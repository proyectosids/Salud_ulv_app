// FRASES DE BIENVENIDA DEL HOME (archivo nuevo)
//
// Debajo de "¡Hola, …!" se muestra una de estas frases, elegida al azar cada
// vez que la app se abre desde cero. Cambiar de pestaña o volver desde segundo
// plano conserva la misma. No marcan género.

import 'dart:math';

const List<String> welcomeMessages = [
  '¡Qué gusto verte de nuevo!',
  '¡Nos alegra tenerte en Salud ULV!',
  '¿Qué te parece una caminata hoy?',
  '¿Sales a correr un rato?',
  'La bici te espera. ¿Damos una vuelta?',
  'Cada paso cuenta. ¿Empezamos?',
  'Hoy es un buen día para moverte.',
  'Diez minutos de caminata también suman.',
  'Un poco cada día logra mucho.',
  'La constancia vale más que la velocidad.',
  'Tu próximo logro empieza con un paso.',
  '¿Todo listo para tu siguiente actividad?',
  '¿Ya viste tu progreso reciente?',
  'Ponte una meta y ve por ella.',
  'En grupo se avanza mejor. ¡Visita el tuyo!',
  'Registra tus medidas y sigue tus avances.',
  '¿Qué tal un recorrido nuevo hoy?',
  'Estírate un poco y ¡a moverse!',
  'Tu salud te agradece este momento.',
  'Toma agua y disfruta tu día.',
];

/// Elige una frase al azar.
String pickWelcomeMessage(Random random) =>
    welcomeMessages[random.nextInt(welcomeMessages.length)];

/// Frase de esta apertura. Un final de nivel superior se calcula una sola vez,
/// la primera vez que se lee, y dura lo que dure el proceso de la app.
final String sessionWelcomeMessage = pickWelcomeMessage(Random());
