// RECORDATORIO DE EJERCICIO · armado de sus piezas (archivo nuevo).

import 'package:salud_ulv_app/src/core/data/source/local/preferences/motivation_reminder_store.dart';
import 'package:salud_ulv_app/src/core/usecase/notifications/motivation_reminder_usecase.dart';
import 'package:salud_ulv_app/src/features/services/motivation_notification_service.dart';

MotivationReminderUseCase? _useCase;

/// Siempre la misma: la app la usa desde varios sitios.
MotivationReminderUseCase createMotivationReminderUseCase() =>
    _useCase ??= MotivationReminderUseCase(
      repo: const MotivationReminderStore(),
      notifications: MotivationNotificationService(),
    );
