// RECORDATORIO DE EJERCICIO · implementación (archivo nuevo).
//
// Usa flutter_local_notifications (ya era dependencia). Cada día se programa
// por separado para que lleve su propio mensaje. Hora aproximada: no se pide el
// permiso de alarmas exactas, así que Android puede retrasarla un poco.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:salud_ulv_app/src/core/models/motivation_reminder.dart';
import 'package:salud_ulv_app/src/core/repositories/services/motivation_notification_service.dart';
import 'package:salud_ulv_app/src/core/services/motivation_reminder_plan.dart';
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';
import 'package:salud_ulv_app/src/features/services/notification_theme_color.dart';
import 'package:timezone/timezone.dart' as tz;

class MotivationNotificationService implements IMotivationNotificationService {
  MotivationNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _channelId = 'exercise_motivation';
  static const _channelName = 'Recordatorio de ejercicio';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  Future<void> _prepare() => _ready ??= initializeLocalNotifications(_plugin);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> requestPermission() async {
    await _prepare();
    if (defaultTargetPlatform == TargetPlatform.android) {
      // null = Android anterior al 13, que no pide permiso.
      await _android?.requestNotificationsPermission();
      return hasPermission();
    }
    return await _ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<bool> hasPermission() async {
    await _prepare();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _android?.areNotificationsEnabled() ?? false;
    }
    return (await _ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async {
    await _prepare();
    final color = await loadNotificationColor();
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Un mensaje diario para animarte a moverte.',
        icon: notificationSmallIcon,
        color: color,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
      ),
    );

    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        // El instante exacto en UTC: la fecha local ya considera la zona y el
        // cambio de horario del teléfono.
        scheduledDate: tz.TZDateTime.from(reminder.date, tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: motivationPayload,
      );
    }
  }

  @override
  Future<void> cancel() async {
    await _prepare();
    for (var i = 0; i < motivationReminderIdSpan; i++) {
      await _plugin.cancel(id: motivationReminderBaseId + i);
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}
