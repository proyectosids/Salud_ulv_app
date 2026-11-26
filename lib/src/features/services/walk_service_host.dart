// UC-202 · ANFITRIÓN DE LA CAMINATA EN EL SERVICIO (archivo nuevo)
//
// Corre DENTRO del servicio en segundo plano de Android (otro isolate, sin
// pantalla). Aloja el rastreador supervisado de la caminata y atiende las
// órdenes que le manda la app. Como el motor vive aquí y no en la app, la
// actividad sigue registrándose, pausándose y guardándose aunque la app se
// cierre por completo.
//
//  • Atiende walk.start / pause / resume / save / discard / sync (una a la
//    vez, en orden) y responde cada una con walk.ack.
//  • Cada segundo ([publish]) manda a la app la foto del estado y actualiza la
//    notificación del servicio con los datos de la caminata.
//  • Cuando la supervisión detiene la actividad (inactividad o medianoche),
//    avisa a la app, deja el aviso del sistema y pide cerrar el servicio.
//  • Fase 2 (modo automático): atiende walk.auto.set y avisa cuando una
//    actividad empieza sola. Quien escucha el podómetro en reposo es el propio
//    rastreador supervisado ([SupervisedWalkTracker.setAutomaticRecording]).
//
// No toca el plugin directamente: recibe un [WalkServiceTransport] y callbacks,
// así se prueba con un canal falso.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/supervised_walk_tracker.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_protocol.dart';

class WalkServiceHost {
  WalkServiceHost({
    required this.transport,
    required this.tracker,
    required this.onNotification,
    required this.onSessionEnded,
    this.onSessionStarted,
    this.onAutomaticChanged,
    this.loadRoute,
  });

  final WalkServiceTransport transport;
  final SupervisedWalkTracker tracker;

  /// Datos para la notificación fija del servicio. El segundo valor es
  /// "en marcha": false = en pausa.
  final void Function(ExerciseNotificationData data, bool isTracking)
  onNotification;

  /// La actividad terminó (guardada, descartada o detenida sola): el servicio
  /// puede cerrarse.
  final void Function() onSessionEnded;

  /// UC-202 · Fase 2: una actividad empezó (a mano o sola). El servicio lo usa
  /// para mantener despierto el procesador mientras dure.
  final void Function()? onSessionStarted;

  /// UC-202 · Fase 2: el modo automático se activó o desactivó.
  final void Function(bool enabled)? onAutomaticChanged;

  /// Recorrido de la actividad en curso, para que la app redibuje la ruta al
  /// reabrirse. Opcional.
  final Future<List<Coordinates>?> Function()? loadRoute;

  static const _rememberedRequests = 20;

  /// Las órdenes se atienden una a una: un guardar y un cerrar el servicio no
  /// deben pisarse.
  Future<void> _queue = Future<void>.value();
  final Map<String, WalkAck> _answered = {};
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  void attach() {
    _handle(WalkServiceMessages.start, _onStart);
    _handle(WalkServiceMessages.pause, _onPause);
    _handle(WalkServiceMessages.resume, _onResume);
    _handle(WalkServiceMessages.save, _onSave);
    _handle(WalkServiceMessages.discard, _onDiscard);
    _handle(WalkServiceMessages.sync, _onSync);
    _handle(WalkServiceMessages.autoSet, _onAutoSet);
    _subscriptions.add(tracker.sessionEvents.listen(_onSessionEvent));
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  /// Hay una actividad en marcha o en pausa.
  bool get isSessionActive => tracker.isActive;

  /// El modo automático está activo (el servicio debe quedarse a la espera de
  /// movimiento aunque no haya actividad).
  bool get automaticEnabled => tracker.automaticRecordingEnabled;

  /// Activa o desactiva el modo automático. También lo usa el servicio al
  /// arrancar, con el valor guardado en las preferencias.
  Future<bool> setAutomatic(bool enabled) async {
    final applied = await tracker.setAutomaticRecording(enabled);
    if (applied) onAutomaticChanged?.call(enabled);
    return applied;
  }

  /// Termina cuando se atendieron todas las órdenes recibidas hasta ahora
  /// (p. ej. antes de cerrar el servicio, para no cortar un guardado).
  Future<void> whenIdle() => _queue;

  /// Se llama cada segundo. Sin actividad no hace nada.
  void publish() {
    if (!tracker.isActive) return;
    // Corre dentro del temporizador del servicio, justo antes de refrescar la
    // notificación: si lanzara, el resto del ciclo se perdería y la notificación
    // dejaría de actualizarse.
    try {
      final snapshot = _snapshotNow();
      transport.invoke(WalkServiceMessages.state, snapshot.toMap());
      onNotification(
        _notificationFor(snapshot),
        snapshot.phase == WalkSessionPhase.tracking,
      );
    } catch (error, stackTrace) {
      debugPrint('Walk host publish failed: $error\n$stackTrace');
    }
  }

  // ── Órdenes ───────────────────────────────────────────────────────────

  void _handle(
    String method,
    Future<void> Function(Map<String, dynamic> args) handler,
  ) {
    _subscriptions.add(
      transport.on(method).listen((args) {
        _queue = _queue.then((_) => handler(args ?? const {})).catchError((
          Object error,
          StackTrace stackTrace,
        ) {
          debugPrint('Walk host command $method failed: $error');
        });
      }),
    );
  }

  Future<void> _onStart(Map<String, dynamic> args) async {
    final id = _requestId(args);
    if (_replayIfAnswered(id)) return;

    // La app reintenta la orden hasta recibir respuesta: si la actividad ya
    // está en marcha, es un reintento y se confirma sin abrir otra.
    var ack = WalkAck(requestId: id, ok: true);
    if (!tracker.isActive) {
      try {
        await tracker.start();
        if (!tracker.isActive) {
          ack = WalkAck(
            requestId: id,
            ok: false,
            error: 'No hay una sesión de usuario activa',
          );
        }
      } catch (error) {
        ack = WalkAck(requestId: id, ok: false, error: '$error');
      }
    }
    _respond(ack);
    if (ack.ok) {
      onSessionStarted?.call();
      publish();
    }
  }

  Future<void> _onPause(Map<String, dynamic> args) async {
    tracker.pause();
    publish();
  }

  Future<void> _onResume(Map<String, dynamic> args) async {
    tracker.resume();
    publish();
  }

  Future<void> _onSave(Map<String, dynamic> args) async {
    final id = _requestId(args);
    if (_replayIfAnswered(id)) return;

    WalkAck ack;
    try {
      await tracker.save();
      ack = WalkAck(requestId: id, ok: true);
    } on ExerciseValidationException catch (error) {
      ack = WalkAck(
        requestId: id,
        ok: false,
        error: error.message,
        isValidation: true,
      );
    } catch (error) {
      debugPrint('Walk save failed: $error');
      ack = WalkAck(
        requestId: id,
        ok: false,
        error: 'No se pudo guardar la actividad',
      );
    }
    _respond(ack);
    onSessionEnded();
  }

  Future<void> _onDiscard(Map<String, dynamic> args) async {
    final id = _requestId(args);
    if (_replayIfAnswered(id)) return;

    WalkAck ack;
    try {
      await tracker.discard();
      ack = WalkAck(requestId: id, ok: true);
    } catch (error) {
      ack = WalkAck(requestId: id, ok: false, error: '$error');
    }
    _respond(ack);
    onSessionEnded();
  }

  Future<void> _onAutoSet(Map<String, dynamic> args) async {
    final id = _requestId(args);
    if (_replayIfAnswered(id)) return;

    WalkAck ack;
    try {
      final applied = await setAutomatic(args['enabled'] == true);
      ack = applied
          ? WalkAck(requestId: id, ok: true)
          : WalkAck(
              requestId: id,
              ok: false,
              error: 'El modo automático no está disponible',
            );
    } catch (error) {
      ack = WalkAck(requestId: id, ok: false, error: '$error');
    }
    _respond(ack);
  }

  /// La app acaba de abrirse y pregunta si hay una actividad en curso.
  Future<void> _onSync(Map<String, dynamic> args) async {
    final id = _requestId(args);
    var snapshot = _snapshotNow();
    if (snapshot.isActive && loadRoute != null) {
      try {
        snapshot = snapshot.withRoute(await loadRoute!());
      } catch (error) {
        debugPrint('Could not load the route to restore: $error');
      }
    }
    // Sin recordar la respuesta: cada sync debe reflejar el estado de ahora.
    transport.invoke(
      WalkServiceMessages.ack,
      WalkAck(requestId: id, ok: true, snapshot: snapshot).toMap(),
    );
  }

  void _onSessionEvent(WalkSessionEvent event) {
    transport.invoke(WalkServiceMessages.event, walkEventToMap(event));
    if (event is WalkAutoStopped) {
      onSessionEnded();
    } else {
      if (event is WalkAutoStarted) onSessionStarted?.call();
      publish(); // que la notificación y la app cambien al instante
    }
  }

  // ── Interno ───────────────────────────────────────────────────────────

  WalkSessionSnapshot _snapshotNow() {
    if (!tracker.isActive) return const WalkSessionSnapshot();
    final reason = tracker.pauseReason;
    return WalkSessionSnapshot(
      phase: reason == WalkPauseReason.none
          ? WalkSessionPhase.tracking
          : WalkSessionPhase.paused,
      pauseReason: reason,
      elapsed: tracker.elapsed ?? Duration.zero,
      distanceMeters: tracker.distance,
      steps: tracker.steps,
      caloriesBurned: tracker.caloriesBurned,
      startLocation: tracker.startLocation,
      currentLocation: tracker.currentLocation,
    );
  }

  ExerciseNotificationData _notificationFor(WalkSessionSnapshot snapshot) {
    return ExerciseNotificationData(
      activity: NotificationActivity.walk,
      distanceMeters: snapshot.distanceMeters ?? 0,
      elapsedSeconds: snapshot.elapsed.inSeconds,
      steps: snapshot.steps,
      caloriesBurned: snapshot.caloriesBurned,
      cadence: averageCadence(steps: snapshot.steps, elapsed: snapshot.elapsed),
      pauseReason: snapshot.pauseReason,
    );
  }

  String _requestId(Map<String, dynamic> args) =>
      args['requestId'] as String? ?? '';

  /// Si esta orden ya se respondió (la app reintentó), repite la respuesta.
  bool _replayIfAnswered(String id) {
    final previous = _answered[id];
    if (previous == null) return false;
    transport.invoke(WalkServiceMessages.ack, previous.toMap());
    return true;
  }

  void _respond(WalkAck ack) {
    if (ack.requestId.isNotEmpty) {
      _answered[ack.requestId] = ack;
      if (_answered.length > _rememberedRequests) {
        _answered.remove(_answered.keys.first);
      }
    }
    transport.invoke(WalkServiceMessages.ack, ack.toMap());
  }
}
