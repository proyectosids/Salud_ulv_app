// RECORDATORIO DE EJERCICIO · almacén en SharedPreferences (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/motivation_reminder_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MotivationReminderStore implements IMotivationReminderRepo {
  const MotivationReminderStore();

  static const enabledKey = 'motivation_reminder_enabled';
  static const hourKey = 'motivation_reminder_hour';
  static const minuteKey = 'motivation_reminder_minute';
  static const messageShiftKey = 'motivation_reminder_message_shift';

  @override
  Future<MotivationReminder> load() async {
    final preferences = await SharedPreferences.getInstance();
    final hour = preferences.getInt(hourKey);
    final minute = preferences.getInt(minuteKey);

    return MotivationReminder(
      enabled: preferences.getBool(enabledKey) ?? false,
      // Un valor fuera de rango se lee como el predeterminado.
      hour: hour != null && hour >= 0 && hour < 24
          ? hour
          : MotivationReminder.defaultHour,
      minute: minute != null && minute >= 0 && minute < 60 ? minute : 0,
      messageShift: preferences.getInt(messageShiftKey) ?? 0,
    );
  }

  @override
  Future<void> save(MotivationReminder reminder) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = [
      await preferences.setInt(hourKey, reminder.hour),
      await preferences.setInt(minuteKey, reminder.minute),
      await preferences.setInt(messageShiftKey, reminder.messageShift),
      await preferences.setBool(enabledKey, reminder.enabled),
    ];
    if (saved.contains(false)) {
      throw StateError('No se pudo guardar el recordatorio.');
    }
  }
}
