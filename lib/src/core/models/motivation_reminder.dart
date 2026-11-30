// RECORDATORIO DE EJERCICIO · modelo (archivo nuevo).
//
// Lo que la persona eligió en Perfil > Recordatorios. Empieza apagado y a las
// 6:00.
//
// CAMBIO (mensaje repetido): [messageShift] adelanta el mensaje cada vez que la
// persona enciende el recordatorio o cambia la hora; así, aunque sea el mismo
// día, el siguiente aviso trae otro texto.

class MotivationReminder {
  const MotivationReminder({
    this.enabled = false,
    this.hour = defaultHour,
    this.minute = 0,
    this.messageShift = 0,
  });

  static const int defaultHour = 6;

  final bool enabled;

  /// Hora del día, 0-23.
  final int hour;
  final int minute;

  /// Cuántos mensajes se han adelantado (no lo elige la persona).
  final int messageShift;

  MotivationReminder copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    int? messageShift,
  }) => MotivationReminder(
    enabled: enabled ?? this.enabled,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    messageShift: messageShift ?? this.messageShift,
  );

  @override
  bool operator ==(Object other) =>
      other is MotivationReminder &&
      other.enabled == enabled &&
      other.hour == hour &&
      other.minute == minute &&
      other.messageShift == messageShift;

  @override
  int get hashCode => Object.hash(enabled, hour, minute, messageShift);
}

/// Una notificación concreta ya calculada.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.date,
    required this.title,
    required this.body,
  });

  final int id;

  /// Fecha y hora locales.
  final DateTime date;
  final String title;
  final String body;
}
