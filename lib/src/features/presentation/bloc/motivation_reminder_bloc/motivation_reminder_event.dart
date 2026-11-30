// RECORDATORIO DE EJERCICIO · eventos (archivo nuevo).

abstract class MotivationReminderEvent {
  const MotivationReminderEvent();
}

class LoadMotivationReminderEvent extends MotivationReminderEvent {
  const LoadMotivationReminderEvent();
}

class ToggleMotivationReminderEvent extends MotivationReminderEvent {
  const ToggleMotivationReminderEvent(this.enabled);

  final bool enabled;
}

class ChangeMotivationReminderTimeEvent extends MotivationReminderEvent {
  const ChangeMotivationReminderTimeEvent(this.hour, this.minute);

  final int hour;
  final int minute;
}

class OpenMotivationReminderSettingsEvent extends MotivationReminderEvent {
  const OpenMotivationReminderSettingsEvent();
}
