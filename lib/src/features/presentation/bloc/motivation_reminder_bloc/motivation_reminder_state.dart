// RECORDATORIO DE EJERCICIO · estados (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';

class MotivationReminderState {
  const MotivationReminderState({
    this.reminder = const MotivationReminder(),
    this.permissionGranted = true,
    this.busy = false,
  });

  final MotivationReminder reminder;

  /// false = está encendido pero el teléfono tiene bloqueados los avisos.
  final bool permissionGranted;

  final bool busy;
}

/// Se guardó un cambio hecho por la persona (para avisarle).
class MotivationReminderChanged extends MotivationReminderState {
  const MotivationReminderChanged({required super.reminder});
}

/// Quiso encenderlo y el teléfono no dio permiso.
class MotivationReminderPermissionDenied extends MotivationReminderState {
  const MotivationReminderPermissionDenied({required super.reminder});
}

class MotivationReminderFailed extends MotivationReminderState {
  const MotivationReminderFailed({
    required super.reminder,
    super.permissionGranted,
  });
}
