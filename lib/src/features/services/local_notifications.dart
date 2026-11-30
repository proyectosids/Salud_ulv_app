// NOTIFICACIONES LOCALES · configuración común y toques (archivo nuevo).
//
// flutter_local_notifications guarda UN solo "qué hacer al tocar": cada vez que
// se inicializa, reemplaza el anterior. Por eso todo el que la use (avisos de
// la caminata y recordatorio de ejercicio) la inicializa con esta función.
//
// Inicializar aquí no pide permisos: cada uno los pide cuando los necesita.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Marca de la notificación que, al tocarla, abre Actividades.
const String motivationPayload = 'motivation_activity';

/// Icono pequeño de las notificaciones de Android (silueta del logo).
const String notificationSmallIcon = 'ic_stat_salud';

/// true cuando se tocó el recordatorio y falta abrir Actividades. Lo atiende y
/// lo baja MainWrapper.
final ValueNotifier<bool> openActivityRequest = ValueNotifier(false);

Future<void> initializeLocalNotifications(
  FlutterLocalNotificationsPlugin plugin,
) async {
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings(notificationSmallIcon),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    ),
    onDidReceiveNotificationResponse: handleNotificationTap,
  );
}

void handleNotificationTap(NotificationResponse response) {
  if (response.payload == motivationPayload) openActivityRequest.value = true;
}

/// Al arrancar: registra los toques y revisa si la app se abrió tocando el
/// recordatorio. Nunca lanza.
Future<void> prepareNotificationTaps([
  FlutterLocalNotificationsPlugin? plugin,
]) async {
  try {
    final notifications = plugin ?? FlutterLocalNotificationsPlugin();
    await initializeLocalNotifications(notifications);
    final launch = await notifications.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
      handleNotificationTap(response);
    }
  } catch (error) {
    debugPrint('No se pudieron preparar las notificaciones: $error');
  }
}
