import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
// UC-203: datos de la actividad en curso para la notificación
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';
// CAMBIO (notificaciones con color): color de la paleta elegida.
import 'package:salud_ulv_app/src/features/services/notification_theme_color.dart';
// UC-202: el motor de la caminata vive en este servicio (Android)
import 'package:salud_ulv_app/src/core/data/source/local/preferences/exercise_preferences_store.dart';
import 'package:salud_ulv_app/src/features/services/service_lifecycle.dart';
import 'package:salud_ulv_app/src/features/services/service_power_guard.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_host.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_protocol.dart';
import 'package:salud_ulv_app/src/features/services/walk_tracker_factory.dart';

final FlutterBackgroundService backgroundService = FlutterBackgroundService();

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  // UC-202 · Fase 2: con el modo automático activado el servicio de Android debe
  // arrancar solo —al abrir la app y al encender el teléfono— para seguir atento
  // al movimiento. Sin él, todo queda como antes (el servicio solo arranca al
  // iniciar una actividad). configure() se ejecuta en cada arranque de la app y
  // reescribe estas dos opciones, por eso se leen aquí de las preferencias.
  final automatic = await _isAutomaticRecordingSaved();

  await service.configure(
    iosConfiguration: IosConfiguration(
      autoStart: false, // <- agregar
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      isForegroundMode: true,
      autoStart: automatic,
      autoStartOnBoot: automatic,
      initialNotificationTitle: automatic
          ? automaticRecordingTitle
          : 'Actividad',
      initialNotificationContent: automatic
          ? automaticRecordingContent
          : 'Iniciando...',
    ),
  );
}

// UC-202 · Fase 2: ¿dejó la persona activado el modo automático? Nunca lanza: si
// no se puede leer, el servicio se comporta como en modo manual.
Future<bool> _isAutomaticRecordingSaved() async {
  try {
    final mode = await const ExercisePreferencesStore().loadWalkRecordingMode();
    return mode.isAutomatic;
  } catch (error) {
    debugPrint('Could not read the walk recording mode: $error');
    return false;
  }
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  // UC-202: ahora este isolate ejecuta el motor de la caminata y sus debugPrint
  // (coordenadas, pasos, identificadores). main() los silencia en release, pero
  // main() no corre aquí, así que se silencian también en el servicio.
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  bool isTracking = false;

  // UC-203: últimos datos de la actividad enviados por la app. El servicio
  // corre en otro isolate y no tiene acceso a los rastreadores, así que la app
  // se los manda con updateExerciseNotification(). Null = aún no hay datos.
  ExerciseNotificationData? latestActivity;
  // Cuándo reenviar la notificación (ver ServiceNotificationGate).
  final notificationGate = ServiceNotificationGate();

  // UC-202: anfitrión del motor de la caminata. Vive aquí y no en la app para
  // que la actividad siga registrándose, pausándose y guardándose con la app
  // cerrada. La app lo controla a distancia (ver RemoteWalkTracker).
  WalkServiceHost? walkHost;
  var activityEnded = false; // muestra "Actividad finalizada" hasta cerrarse

  // UC-202 · Fase 2 (modo automático)
  //  • uiExerciseBusy: la persona tiene una actividad en curso desde la pantalla
  //    (running, ciclismo o una caminata manual); el modo automático no inicia
  //    una caminata encima. Se deduce de los mensajes start/stopTracking.
  //  • power: el procesador solo se mantiene despierto mientras dura una
  //    actividad (ver ServicePowerGuard).
  var uiExerciseBusy = false;
  const power = ServicePowerGuard();

  bool sessionActive() => walkHost?.isSessionActive ?? false;

  // Un cierre pendiente se anula si la app vuelve a pedir el servicio (ver
  // service_lifecycle.dart). Todo cierre pasa por stopNow.
  final stopGuard = ServiceStopGuard();
  void stopNow() {
    stopGuard.markStopping();
    service.stopSelf();
  }

  // La notificación fija del modo automático en reposo se ve normal 10 s y luego
  // baja a prioridad mínima (oculta en la sección silenciosa); las demás apps no
  // dejan una notificación llamativa. Android exige que exista, no que se vea.
  Timer? quietTimer;
  void scheduleQuietNotification() {
    quietTimer?.cancel();
    quietTimer = Timer(const Duration(seconds: 10), () {
      final idle =
          walkHost?.automaticEnabled == true &&
          !sessionActive() &&
          !uiExerciseBusy;
      if (!idle) return;
      unawaited(
        loadNotificationColor().then(
          (color) => power.showQuietNotification(
            title: automaticRecordingTitle,
            content: automaticRecordingContent,
            color: color.toARGB32(),
          ),
        ),
      );
    });
  }

  // Sin modo automático ni actividad, el servicio no tiene nada que hacer.
  void stopWhenNothingToDo(int ticket) {
    if (!stopGuard.canStop(ticket) ||
        walkHost?.automaticEnabled == true ||
        sessionActive() ||
        uiExerciseBusy) {
      return;
    }
    unawaited(power.releaseWhenIdle());
    stopNow();
  }

  try {
    if (service is AndroidServiceInstance) {
      service.on('setAsForeground').listen((event) {
        service.setAsForegroundService();
        // Al volver a primer plano Android muestra el último texto que guardó
        // el plugin (puede ser "Iniciando..."): se reenvía el actual.
        notificationGate.reset();
      });

      service.on('setAsBackground').listen((event) {
        // UC-202 · Fase 2: con el modo automático el servicio sigue en primer
        // plano (Android lo exige para seguir leyendo el podómetro).
        if (walkHost?.automaticEnabled == true) return;
        service.setAsBackgroundService();
      });
    }

    service.on('startTracking').listen((event) {
      isTracking = true;
      uiExerciseBusy = true; // UC-202 · Fase 2
    });

    service.on('pauseTracking').listen((event) {
      isTracking = false;
    });

    service.on('stopTracking').listen((event) {
      isTracking = false;
      uiExerciseBusy = false; // UC-202 · Fase 2
      latestActivity = null; // la siguiente actividad empieza sin datos viejos
      notificationGate.reset();
    });

    // UC-203: la app envía distancia, tiempo y pasos de la actividad en curso.
    service.on('updateActivity').listen((event) {
      if (event == null) return;
      latestActivity = ExerciseNotificationData.fromMap(event);
    });

    // UC-202: la caminata se atiende desde aquí. Las órdenes de la app llegan
    // por walk.*; el estado y la notificación salen en cada segundo (abajo).
    // Solo en Android: en iOS no hay servicio equivalente y la caminata corre
    // en la propia app (ver main.dart).
    if (defaultTargetPlatform == TargetPlatform.android) {
      walkHost = createWalkServiceHost(
        transport: WalkServiceTransport(on: service.on, invoke: service.invoke),
        onNotification: (data, tracking) {
          latestActivity = data;
          isTracking = tracking;
          activityEnded = false;
        },
        onSessionEnded: () {
          // La actividad terminó (guardada, descartada o detenida sola). Se
          // deja un momento para que salga el aviso final y el servicio se
          // cierra, salvo que mientras tanto se haya iniciado otra.
          latestActivity = null;
          isTracking = false;
          uiExerciseBusy = false; // UC-202 · Fase 2
          unawaited(power.releaseWhenIdle());

          // UC-202 · Fase 2: con el modo automático el servicio NO se cierra:
          // vuelve a quedar atento al siguiente movimiento.
          if (walkHost?.automaticEnabled == true) {
            activityEnded = false;
            return;
          }

          activityEnded = true;
          final ticket = stopGuard.ticket;
          Future<void>.delayed(const Duration(seconds: 3), () async {
            final host = walkHost;
            if (host != null && host.isSessionActive) return;
            await host?.whenIdle();
            // Mientras tanto la app pudo iniciar otra actividad.
            if (uiExerciseBusy || !stopGuard.canStop(ticket)) return;
            unawaited(power.releaseWhenIdle());
            stopNow();
          });
        },
        // UC-202 · Fase 2: una actividad empezó (a mano o sola): el procesador
        // no debe dormir mientras se registra.
        onSessionStarted: () {
          activityEnded = false;
          unawaited(power.holdForSession());
        },
        // UC-202 · Fase 2: se activó o desactivó el modo automático.
        onAutomaticChanged: (enabled) {
          if (service is AndroidServiceInstance) {
            // Que el servicio arranque solo al encender el teléfono mientras el
            // modo esté activo (y deje de hacerlo al desactivarlo).
            service.setAutoStartOnBootMode(enabled);
            if (enabled) service.setAsForegroundService();
          }
          if (enabled) {
            // Se vuelve a mostrar con el texto normal (setAsForeground la restaura)
            // y a los 10 s baja a mínima.
            notificationGate.reset();
            scheduleQuietNotification();
            if (!sessionActive()) unawaited(power.releaseWhenIdle());
          } else {
            // Un instante después, para que la confirmación a la app salga antes
            // de cerrar el servicio (stopWhenNothingToDo vuelve a comprobar que
            // sigue sin haber nada que hacer).
            final ticket = stopGuard.ticket;
            Future<void>.delayed(
              const Duration(seconds: 1),
              () => stopWhenNothingToDo(ticket),
            );
          }
        },
        canStartAutomatically: () => !uiExerciseBusy,
      )..attach();

      // La app se abre de nuevo: no puede traer una actividad propia en curso
      // (si la hubo murió con ella); la caminata, si la hay, la retoma el motor.
      service.on(WalkServiceMessages.sync).listen((_) {
        uiExerciseBusy = false;
      });

      // UC-202 · Fase 2: si la persona dejó el modo automático activado, el
      // servicio arranca ya atento al movimiento (p. ej. tras reiniciar el
      // teléfono o si el sistema lo volvió a levantar).
      unawaited(_restoreAutomaticRecording(walkHost));
    }

    service.on('stopService').listen((event) async {
      final ticket = stopGuard.ticket;
      // UC-202: antes de cerrar, termina el guardado que pudiera estar en curso.
      await walkHost?.whenIdle();

      // UC-202 · Fase 2: con el modo automático el servicio no se cierra: la
      // app lo pide al terminar cada actividad, pero debe seguir a la espera.
      if (walkHost?.automaticEnabled == true) {
        latestActivity = null;
        isTracking = false;
        uiExerciseBusy = false;
        activityEnded = false;
        if (!sessionActive()) unawaited(power.releaseWhenIdle());
        return;
      }

      // La app pidió el servicio otra vez mientras se esperaba.
      if (!stopGuard.canStop(ticket)) return;
      unawaited(power.releaseWhenIdle());
      stopNow();
    });

    // Va después de todos los listeners: confirmar significa "ya te escucho".
    service.on(serviceKeepAliveMessage).listen((event) {
      if (!stopGuard.keepAlive()) return;
      service.invoke(serviceReadyMessage, {'id': event?['id']});
    });

    Timer.periodic(const Duration(seconds: 1), (timer) async {
      // UC-202: manda a la app el estado de la caminata y refresca los datos
      // de la notificación (sin actividad de caminata no hace nada).
      walkHost?.publish();

      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          // UC-203: con datos de la actividad se muestran en la notificación;
          // sin ellos (arranque) se conserva el texto anterior.
          final activity = latestActivity;
          final title = activity?.title ?? "Salud ULV";
          // UC-202 · Fase 2: sin actividad y con el modo automático, la
          // notificación fija explica que el servicio está atento al movimiento.
          final automaticIdle =
              walkHost?.automaticEnabled == true &&
              !sessionActive() &&
              !uiExerciseBusy;
          final content =
              activity?.content(isTracking: isTracking) ??
              (activityEnded
                  ? "Actividad finalizada"
                  : automaticIdle
                  ? automaticRecordingContent
                  : isTracking
                  ? "Actividad en curso"
                  : "Actividad en pausa");

          // Se actualiza al cambiar el texto y se repite cada pocos segundos
          // por si una actualización no llegó a mostrarse. En reposo del modo
          // automático no se repite: desharía la notificación de baja
          // prioridad.
          if (notificationGate.shouldSend(
            title,
            content,
            allowRefresh: !automaticIdle,
          )) {
            // CAMBIO (notificaciones con color): primero el plugin (guarda el
            // texto) y enseguida la misma notificación con el color.
            final color = await loadNotificationColor();
            await service.setForegroundNotificationInfo(
              title: title,
              content: content,
            );
            await power.showSessionNotification(
              title: title,
              content: content,
              color: color.toARGB32(),
            );
            // UC-202: el texto de reposo del modo automático solo se deja visible
            // 10 s.
            if (automaticIdle && activity == null && !activityEnded) {
              scheduleQuietNotification();
            }
          }
        }
      }

      debugPrint('Background service running');

      service.invoke('update', {'isTracking': isTracking});
    });
  } catch (e, st) {
    debugPrint('onStart error: $e\n$st');
    // UC-202: si el arranque falla, el servicio se quedaba en "Iniciando..." sin
    // decir por qué. Se muestra el error en la notificación para poder verlo.
    if (service is AndroidServiceInstance) {
      final text = '$e'.replaceAll('\n', ' ');
      service.setForegroundNotificationInfo(
        title: 'Salud ULV · error al iniciar',
        content: text.length > 180 ? text.substring(0, 180) : text,
      );
    }
  }
}

// UC-202 · Fase 2: al arrancar el servicio, activa el modo automático si la
// persona lo dejó activado. Nunca lanza.
Future<void> _restoreAutomaticRecording(WalkServiceHost? host) async {
  if (host == null) return;
  try {
    final mode = await const ExercisePreferencesStore().loadWalkRecordingMode();
    if (mode.isAutomatic) await host.setAutomatic(true);
  } catch (error) {
    debugPrint('Could not restore the automatic walk recording: $error');
  }
}

// ============================================================
// FUNCIONES PARA CONTROLAR EL SERVICIO DESDE LA APP
// ============================================================

// Arranca el servicio y, en Android, no vuelve hasta que confirma que está
// escuchando: las órdenes que se manden después (empezar, parar) no se pierden.
Future<void> startBackgroundService() async {
  final service = FlutterBackgroundService();

  Future<void> start() async {
    await service.startService();
  }

  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    if (!await service.isRunning()) await start();
    return;
  }

  final id = '${DateTime.now().microsecondsSinceEpoch}';
  final ready = Completer<void>();
  final subscription = service.on(serviceReadyMessage).listen((event) {
    if (event?['id'] == id && !ready.isCompleted) ready.complete();
  });
  try {
    final answered = await ensureServiceReady(
      isRunning: service.isRunning,
      start: start,
      ping: () => service.invoke(serviceKeepAliveMessage, {'id': id}),
      ready: ready.future,
    );
    if (!answered) debugPrint('Background service did not answer');
  } finally {
    await subscription.cancel();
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

// UC-202: canal de la app (UI) con el servicio, para controlar la caminata que
// corre en él.
WalkServiceTransport walkServiceUiTransport() {
  final service = FlutterBackgroundService();
  return WalkServiceTransport(on: service.on, invoke: service.invoke);
}

// UC-202: ¿está el servicio en marcha? (al abrir la app, para saber si hay una
// caminata que retomar).
Future<bool> isBackgroundServiceRunning() =>
    FlutterBackgroundService().isRunning();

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
