// RECORDATORIO DE EJERCICIO · qué se programa (archivo nuevo, Dart puro).
//
// Calcula las notificaciones de los próximos días. El mensaje de cada día
// depende de la fecha y del adelanto guardado (messageShift): volver a
// programar (al abrir la app) no repite ni salta mensajes.
//
// CAMBIO (aviso de hoy perdido): los identificadores se reparten en el doble de
// días de los que se programan. Android entrega los avisos aproximados con
// retraso y, con 30 identificadores, al volver a programar después de la hora
// el día +30 reutilizaba el de hoy y borraba el aviso aún sin entregar.

import 'package:salud_ulv_app/src/core/config/motivation_messages.dart';
import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';

/// Días que se dejan programados. iOS admite como máximo 64 pendientes.
const int motivationReminderDays = 30;

/// Identificadores reservados: [motivationReminderIdSpan] a partir de
/// [motivationReminderBaseId].
const int motivationReminderBaseId = 5000;
const int motivationReminderIdSpan = motivationReminderDays * 2;

List<PlannedReminder> planMotivationReminders({
  required DateTime now,
  required int hour,
  required int minute,
  int messageShift = 0,
}) {
  final plan = <PlannedReminder>[];

  for (var offset = 0; plan.length < motivationReminderDays; offset++) {
    // DateTime normaliza el día fuera de mes y respeta el cambio de horario.
    final date = DateTime(now.year, now.month, now.day + offset, hour, minute);
    if (!date.isAfter(now)) continue;

    final day = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(2024)).inDays;

    plan.add(
      PlannedReminder(
        // El de un día no se reutiliza hasta 60 días después.
        id: motivationReminderBaseId + day % motivationReminderIdSpan,
        date: date,
        title: motivationTitle,
        body:
            motivationMessages[(day + messageShift) %
                motivationMessages.length],
      ),
    );
  }

  return plan;
}
