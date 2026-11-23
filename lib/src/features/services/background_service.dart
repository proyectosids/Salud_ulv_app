import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
// UC-203: datos de la actividad en curso para la notificación
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';

final FlutterBackgroundService backgroundService = FlutterBackgroundService();

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  await service.configure(
    iosConfiguration: IosConfiguration(
      autoStart: false, // <- agregar
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      isForegroundMode: true,
      autoStart: false,
      autoStartOnBoot: false,
      initialNotificationTitle: 'Actividad',
      initialNotificationContent: 'Iniciando...',
    ),
  );
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  bool isTracking = false;

  // UC-203: últimos datos de la actividad enviados por la app. El servicio
  // corre en otro isolate y no tiene acceso a los rastreadores, así que la app
  // se los manda con updateExerciseNotification(). Null = aún no hay datos.
  ExerciseNotificationData? latestActivity;
  String? lastTitle;
  String? lastContent;

  try {
    if (service is AndroidServiceInstance) {
      service.on('setAsForeground').listen((event) {
        service.setAsForegroundService();
      });

      service.on('setAsBackground').listen((event) {
        service.setAsBackgroundService();
      });
    }

    service.on('startTracking').listen((event) {
      isTracking = true;
    });

    service.on('pauseTracking').listen((event) {
      isTracking = false;
    });

    service.on('stopTracking').listen((event) {
      isTracking = false;
      latestActivity = null; // la siguiente actividad empieza sin datos viejos
      lastTitle = null;
      lastContent = null;
    });

    // UC-203: la app envía distancia, tiempo y pasos de la actividad en curso.
    service.on('updateActivity').listen((event) {
      if (event == null) return;
      latestActivity = ExerciseNotificationData.fromMap(event);
    });

    service.on('stopService').listen((event) {
      service.stopSelf();
    });

    Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          // UC-203: con datos de la actividad se muestran en la notificación;
          // sin ellos (arranque) se conserva el texto anterior.
          final activity = latestActivity;
          final title = activity?.title ?? "Salud ULV";
          final content =
              activity?.content(isTracking: isTracking) ??
              (isTracking ? "Actividad en curso" : "Actividad en pausa");

          // Solo se actualiza si el texto cambió, para no reemitir la
          // notificación cada segundo sin necesidad.
          if (title != lastTitle || content != lastContent) {
            service.setForegroundNotificationInfo(
              title: title,
              content: content,
            );
            lastTitle = title;
            lastContent = content;
          }
        }
      }

      debugPrint('Background service running');

      service.invoke('update', {'isTracking': isTracking});
    });
  } catch (e, st) {
    debugPrint('onStart error: $e\n$st');
  }
}

// ============================================================
// FUNCIONES PARA CONTROLAR EL SERVICIO DESDE LA APP
// ============================================================

Future<void> startBackgroundService() async {
  final service = FlutterBackgroundService();

  final isRunning = await service.isRunning();

  if (!isRunning) {
    await service.startService();
  }
}

void stopBackgroundService() {
  final service = FlutterBackgroundService();

  service.invoke('stopService');
}

void startExerciseTracking() {
  final service = FlutterBackgroundService();

  service.invoke('setAsForeground');
  service.invoke('startTracking');
}

// UC-203: envía al servicio los datos de la actividad en curso para que los
// muestre en la notificación. Se llama desde la app (isolate principal).
void updateExerciseNotification(ExerciseNotificationData data) {
  FlutterBackgroundService().invoke('updateActivity', data.toMap());
}

void pauseExerciseTracking() {
  final service = FlutterBackgroundService();

  service.invoke('pauseTracking');
}

void stopExerciseTracking() {
  final service = FlutterBackgroundService();

  service.invoke('setAsBackground'); // demota una vez que termina el tracking

  service.invoke('stopTracking');
}

// ============================================================
// FINALIZAR EJERCICIO
// ============================================================

void finishExercise() {
  stopExerciseTracking();
  stopBackgroundService();
}
