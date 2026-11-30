// RECORDATORIO DE EJERCICIO · contrato del guardado (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';

abstract class IMotivationReminderRepo {
  Future<MotivationReminder> load();

  Future<void> save(MotivationReminder reminder);
}
