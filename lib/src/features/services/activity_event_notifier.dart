// UC-202 · AVISOS SUELTOS DE LA CAMINATA CON NOTIFICACIONES LOCALES (archivo nuevo)
//
// Muestra con flutter_local_notifications (ya era dependencia del proyecto) el
// aviso que corresponde cuando la supervisión pausa, reanuda o detiene la
// caminata por su cuenta. Funciona igual desde la app (iOS) o desde el servicio
// en segundo plano (Android): el plugin se inicializa en el isolate que lo use.
//
// Cada sistema tiene lo suyo:
//  • Android: la notificación fija del servicio ya muestra "En pausa por falta
//    de movimiento" (y, al iniciarse sola, los datos de la caminata), así que
//    aquí solo se avisa del final (el servicio se cierra y esa notificación
//    desaparece).
//  • iOS: no existe notificación fija; los avisos son la única forma de enterarse
//    de la pausa o del final con la app en segundo plano.
//
// CAMBIO (recordatorio y color): la librería se inicializa con la configuración
// común (local_notifications.dart) para no anular el toque del recordatorio; en
// Android el aviso lleva el icono y el color de la paleta.
//
// Todos comparten un mismo id: cada aviso reemplaza al anterior, de modo que en
// la pantalla de bloqueo solo queda el estado más reciente.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_event_notifier.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';
import 'package:salud_ulv_app/src/features/services/notification_theme_color.dart';

class ActivityEventNotifier implements IActivityEventNotifier {
  ActivityEventNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _statusId = 4202;
  static const _channelId = 'walk_session_events';
  static const _channelName = 'Avisos de la caminata';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> prepare() => _ready ??= _initialize();

  Future<void> _initialize() async {
    await initializeLocalNotifications(_plugin);
    // Solo alerta: ni sonido ni globo en el ícono. En iOS esto pide el permiso
    // de notificaciones la primera vez.
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true);
  }

  @override
  Future<void> show(WalkSessionEvent event) async {
    // En Android la pausa y el inicio automático ya los muestra la notificación
    // fija del servicio.
    if ((event is WalkAutoPaused || event is WalkAutoStarted) && _isAndroid) {
      return;
    }

    await prepare();

    final message = walkEventMessage(event);
    if (message == null) {
      await _plugin.cancel(id: _statusId); // reanudada: se retira el aviso
      return;
    }

    await _plugin.show(
      id: _statusId,
      title: message.title,
      body: message.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription:
              'Avisa cuando la caminata se inicia sola, se pausa o se detiene por falta de movimiento.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: false,
          enableVibration: false,
          icon: notificationSmallIcon,
          color: await loadNotificationColor(),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: false,
          presentBadge: false,
        ),
      ),
    );
  }
}
