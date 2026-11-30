// RECORDATORIO DE EJERCICIO · reglas (archivo nuevo).
//
//  • Empieza apagado; al encenderlo se pide el permiso del teléfono.
//  • Llega todos los días, aunque ese día ya se haya hecho ejercicio.
//  • Es solo para cuentas de Miembro y se apaga al cerrar sesión.
//
// CAMBIO (aviso de hoy perdido): solo un cambio hecho por la persona borra lo
// programado; [sync] nunca toca el aviso de hoy que siga sin entregar.
//
// CAMBIO (mensaje repetido): cada vez que la persona enciende el recordatorio o
// cambia la hora, se pasa al siguiente mensaje.

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/motivation_reminder_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/motivation_notification_service.dart';
import 'package:salud_ulv_app/src/core/services/motivation_reminder_plan.dart';

class MotivationReminderUseCase {
  const MotivationReminderUseCase({
    required this.repo,
    required this.notifications,
    this.clock = DateTime.now,
  });

  final IMotivationReminderRepo repo;
  final IMotivationNotificationService notifications;
  final DateTime Function() clock;

  Future<MotivationReminder> load() => repo.load();

  Future<bool> hasPermission() => notifications.hasPermission();

  Future<void> openSettings() => notifications.openSettings();

  /// Enciende o apaga. Devuelve null (sin cambiar nada) si se quiso encender y
  /// el teléfono no dio permiso.
  Future<MotivationReminder?> setEnabled(bool enabled) async {
    if (enabled && !await notifications.requestPermission()) return null;
    return _apply((await repo.load()).copyWith(enabled: enabled));
  }

  Future<MotivationReminder> setTime(int hour, int minute) async =>
      _apply((await repo.load()).copyWith(hour: hour, minute: minute));

  /// Deja programado lo que corresponde. Se llama al abrir la app, al volver a
  /// ella y al cambiar la paleta (el color va dentro de cada notificación).
  /// Nunca lanza: un fallo aquí no debe afectar al resto de la app.
  Future<void> sync({required bool isMember}) async {
    try {
      final reminder = await repo.load();
      if (reminder.enabled && isMember) {
        await _schedule(reminder);
      } else {
        await notifications.cancel();
      }
    } catch (error, stackTrace) {
      debugPrint('No se pudo programar el recordatorio: $error\n$stackTrace');
    }
  }

  /// Quita lo programado sin cambiar lo que la persona eligió (sesión vencida).
  /// Nunca lanza.
  Future<void> cancelScheduled() async {
    try {
      await notifications.cancel();
    } catch (error) {
      debugPrint('No se pudo cancelar el recordatorio: $error');
    }
  }

  /// Cierre de sesión o cuenta borrada: lo apaga. Nunca lanza.
  Future<void> turnOff() async {
    try {
      await repo.save((await repo.load()).copyWith(enabled: false));
    } catch (error) {
      debugPrint('No se pudo apagar el recordatorio: $error');
    }
    await cancelScheduled();
  }

  Future<MotivationReminder> _apply(MotivationReminder changed) async {
    final reminder = changed.enabled
        ? changed.copyWith(messageShift: changed.messageShift + 1)
        : changed;
    await repo.save(reminder);
    // Primero se quita todo: no debe quedar un aviso con la hora anterior.
    await notifications.cancel();
    if (reminder.enabled) await _schedule(reminder);
    return reminder;
  }

  Future<void> _schedule(MotivationReminder reminder) => notifications.schedule(
    planMotivationReminders(
      now: clock(),
      hour: reminder.hour,
      minute: reminder.minute,
      messageShift: reminder.messageShift,
    ),
  );
}
