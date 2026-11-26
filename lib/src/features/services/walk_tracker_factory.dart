// UC-202 · FÁBRICA DEL RASTREADOR DE CAMINATA (archivo nuevo)
//
// Arma el motor de la caminata con sus dependencias reales en un solo lugar,
// porque ahora lo necesitan dos sitios distintos según el sistema:
//   • iOS: main.dart (el motor corre dentro de la app).
//   • Android: el servicio en segundo plano (el motor corre allí).
// Así no se duplica la lista de repositorios y sensores.
//
// Fase 2 (modo automático): ambos sitios arman también el AutoWalkController que
// escucha el podómetro en reposo. Se crea antes que el rastreador (que es quien
// inicia la caminata), por eso apunta a él con un cierre diferido.

import 'package:salud_ulv_app/src/core/data/source/local/sensors/accelerometer_sensor.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/geolocator_sensor.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/location_keep_alive.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/platform_step_counter.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/step_calibration_store.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/auto_walk_controller.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/supervised_walk_tracker.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/walk_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/route_points.dart';
import 'package:salud_ulv_app/src/features/services/activity_event_notifier.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_host.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_protocol.dart';

/// Motor real de la caminata (sensores + base de datos), sin supervisión.
WalkActivityUsecase createWalkEngine() {
  return WalkActivityUsecase(
    WalkRepo(),
    WalkSamplesRepo(),
    CurrentUserSession(),
    AnthroLocalStorage(),
    AccelerometerSensor(),
    GeolocatorSensor(),
    const PlatformStepCounter(),
    const StepCalibrationStore(),
  );
}

/// Caminata con supervisión y avisos, lista para usar dentro de la app (iOS).
///
/// [canStartAutomatically]: false cuando la persona tiene otra actividad en
/// curso; el modo automático no inicia una caminata encima.
SupervisedWalkTracker createSupervisedWalkTracker({
  bool Function()? canStartAutomatically,
}) {
  // iOS no tiene servicio: para escuchar el podómetro en reposo la app debe
  // seguir viva, y solo lo está con la ubicación en segundo plano. Se pide la de
  // menor consumo mientras el modo automático espera movimiento; durante una
  // actividad la mantiene el GPS de la propia actividad.
  final keepAlive = LocationKeepAlive();
  late final SupervisedWalkTracker tracker;

  final autoWalk = AutoWalkController(
    stepSource: () => const PlatformStepCounter().idleSteps,
    startSession: () => tracker.startAutomatically(),
    canStart: canStartAutomatically,
    onListeningChanged: (listening) =>
        listening ? keepAlive.start() : keepAlive.stop(),
  );

  return tracker = SupervisedWalkTracker(
    engine: createWalkEngine(),
    notifier: ActivityEventNotifier(),
    autoRecording: autoWalk,
  );
}

/// Anfitrión de la caminata para el servicio en segundo plano (Android).
///
/// [canStartAutomatically]: false cuando la persona tiene otra actividad (running
/// o ciclismo) en curso desde la pantalla.
WalkServiceHost createWalkServiceHost({
  required WalkServiceTransport transport,
  required void Function(ExerciseNotificationData data, bool isTracking)
  onNotification,
  required void Function() onSessionEnded,
  void Function()? onSessionStarted,
  void Function(bool enabled)? onAutomaticChanged,
  bool Function()? canStartAutomatically,
}) {
  final engine = createWalkEngine();
  final samples = WalkSamplesRepo();

  // El servicio en primer plano ya mantiene viva la app: aquí no hace falta la
  // ubicación de "mantener vivo" de iOS.
  late final SupervisedWalkTracker tracker;
  final autoWalk = AutoWalkController(
    stepSource: () => const PlatformStepCounter().idleSteps,
    startSession: () => tracker.startAutomatically(),
    canStart: canStartAutomatically,
  );
  tracker = SupervisedWalkTracker(
    engine: engine,
    notifier: ActivityEventNotifier(),
    autoRecording: autoWalk,
  );

  return WalkServiceHost(
    transport: transport,
    tracker: tracker,
    onNotification: onNotification,
    onSessionEnded: onSessionEnded,
    onSessionStarted: onSessionStarted,
    onAutomaticChanged: onAutomaticChanged,
    // Recorrido hasta ahora, leído de las muestras que el motor guarda cada 2 s.
    loadRoute: () async {
      final data = await samples.getSamples(engine.activityID);
      if (data == null) return null;
      return limitRoutePoints([
        for (final point in validRoutePoints(data))
          Coordinates(latitude: point.latitude, longitude: point.longitude),
      ]);
    },
  );
}
