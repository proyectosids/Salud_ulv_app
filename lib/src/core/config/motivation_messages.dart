// MENSAJES DEL RECORDATORIO DE EJERCICIO (archivo nuevo)
//
// Aquí se editan los textos de la notificación diaria:
//  • [motivationTitle] es el título, igual para todos.
//  • [motivationMessages] son los mensajes. Se envía uno por día, en orden; al
//    encender el recordatorio o cambiar la hora se pasa al siguiente. Se pueden
//    cambiar, agregar o quitar;
//    solo debe quedar al menos uno. Conviene que sean cortos (unas 60 letras)
//    para que se lean completos en la pantalla de bloqueo.
//
// Los cambios se ven la próxima vez que se abre la app.

const String motivationTitle = '¡Hora de moverte!';

const List<String> motivationMessages = [
  'Unos minutos de movimiento cambian tu día.',
  'Tu cuerpo te lo va a agradecer. ¿Salimos a caminar?',
  'Empieza con 10 minutos; lo demás llega solo.',
  'Hoy es un buen día para sumar kilómetros.',
  'No necesitas ser el más rápido, solo empezar.',
  'Muévete hoy para sentirte mejor mañana.',
  'Una caminata corta también cuenta.',
  'Ponte los tenis: tu meta te espera.',
  'La constancia de hoy es la fuerza de mañana.',
  'Respira, estírate y sal a moverte.',
  'Cada paso te acerca a tu meta.',
  'Regálate un rato para tu salud.',
  '¿Mucho que hacer? Un paseo despeja la mente.',
  'Camina, corre o pedalea: tú eliges, pero muévete.',
  'Tu salud es la tarea más importante de hoy.',
];
