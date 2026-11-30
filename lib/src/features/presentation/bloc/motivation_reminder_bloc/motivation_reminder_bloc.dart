// RECORDATORIO DE EJERCICIO · bloc de Perfil > Recordatorios (archivo nuevo).

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';
import 'package:salud_ulv_app/src/core/usecase/notifications/motivation_reminder_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_state.dart';

class MotivationReminderBloc
    extends Bloc<MotivationReminderEvent, MotivationReminderState> {
  MotivationReminderBloc({required this.useCase})
    : super(const MotivationReminderState(busy: true)) {
    on<LoadMotivationReminderEvent>(_onLoad);
    on<ToggleMotivationReminderEvent>(_onToggle);
    on<ChangeMotivationReminderTimeEvent>(_onTime);
    on<OpenMotivationReminderSettingsEvent>((_, _) => useCase.openSettings());
  }

  final MotivationReminderUseCase useCase;

  // Mientras se guarda un cambio no se relee (el cuadro del permiso hace que
  // la app "vuelva" y dispara otra lectura).
  bool _changing = false;

  Future<void> _onLoad(
    LoadMotivationReminderEvent event,
    Emitter<MotivationReminderState> emit,
  ) async {
    if (_changing) return;
    var reminder = const MotivationReminder();
    var granted = true;
    try {
      reminder = await useCase.load();
      if (reminder.enabled) granted = await useCase.hasPermission();
    } catch (error) {
      debugPrint('No se pudo leer el recordatorio: $error');
    }
    if (_changing) return;
    emit(
      MotivationReminderState(reminder: reminder, permissionGranted: granted),
    );
  }

  Future<void> _onToggle(
    ToggleMotivationReminderEvent event,
    Emitter<MotivationReminderState> emit,
  ) => _change(emit, () => useCase.setEnabled(event.enabled));

  Future<void> _onTime(
    ChangeMotivationReminderTimeEvent event,
    Emitter<MotivationReminderState> emit,
  ) => _change(emit, () => useCase.setTime(event.hour, event.minute));

  Future<void> _change(
    Emitter<MotivationReminderState> emit,
    Future<MotivationReminder?> Function() action,
  ) async {
    if (state.busy) return;
    _changing = true;
    final previous = state.reminder;
    emit(MotivationReminderState(reminder: previous, busy: true));
    try {
      final reminder = await action();
      emit(
        reminder == null
            ? MotivationReminderPermissionDenied(reminder: previous)
            : MotivationReminderChanged(reminder: reminder),
      );
    } catch (error, stackTrace) {
      debugPrint('No se pudo cambiar el recordatorio: $error\n$stackTrace');
      // Puede haberse guardado antes de fallar: se muestra lo que quedó.
      var current = previous;
      try {
        current = await useCase.load();
      } catch (_) {}
      emit(MotivationReminderFailed(reminder: current));
    } finally {
      _changing = false;
    }
  }
}
