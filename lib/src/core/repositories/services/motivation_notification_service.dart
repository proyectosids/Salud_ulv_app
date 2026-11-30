// RECORDATORIO DE EJERCICIO · contrato con el teléfono (archivo nuevo).
//
// La implementación está en
// features/services/motivation_notification_service.dart.

import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';

abstract class IMotivationNotificationService {
  /// Pide permiso para mostrar notificaciones; true si quedó concedido.
  Future<bool> requestPermission();

  Future<bool> hasPermission();

  /// Programa [reminders]; los que usen un identificador ya programado lo
  /// reemplazan.
  Future<void> schedule(List<PlannedReminder> reminders);

  /// Quita los recordatorios programados y los visibles. No toca otras
  /// notificaciones de la app.
  Future<void> cancel();

  /// Abre los ajustes del teléfono para esta app.
  Future<void> openSettings();
}
