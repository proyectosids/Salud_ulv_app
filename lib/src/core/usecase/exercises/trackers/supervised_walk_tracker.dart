// UC-202 · CAMINATA SUPERVISADA (archivo nuevo)
//
// Une el rastreador real de la caminata ([IWalkSessionEngine], normalmente
// WalkActivityUsecase) con su supervisión ([WalkSessionSupervisor]) y expone el
// resultado como un rastreador de ejercicio más ([IExerciseTrackUseCase]).
//
// Quien lo use (el bloc en iOS, el servicio en segundo plano en Android) lo
// maneja igual que antes —start / pause / resume / save / discard—, con dos
// diferencias: la actividad se pausa y se detiene sola por inactividad o al
// cambiar el día, y cada cambio llega por [sessionEvents] (y como aviso del
// sistema si se le pasó un [IActivityEventNotifier]).
//
// Fase 2 (modo automático): si se le pasa un [AutoWalkController], además
//  • avisa al controlador cuándo empieza y termina cada actividad, para que
//    suelte y recupere el podómetro (solo admite un oyente) y, tras detener a
//    mano, espere una pausa antes de iniciar otra;
//  • puede iniciar la actividad por sí solo ([startAutomatically]);
//  • se activa y desactiva el modo con [setAutomaticRecording].

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_event_notifier.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_session_supervisor.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/auto_walk_controller.dart';

class SupervisedWalkTracker
    implements
        IExerciseTrackUseCase,
        IStepTrackable,
        ILocationTrackable,
        IAutoSessionTrackable,
        IAutoRecordable {
  SupervisedWalkTracker({
    required this.engine,
    WalkSessionSupervisor? supervisor,
    this._notifier,
    this._autoRecording,
  }) : supervisor = supervisor ?? WalkSessionSupervisor(engine: engine) {
    _eventsSubscription = this.supervisor.events.listen(_announce);
  }

  final IWalkSessionEngine engine;
  final WalkSessionSupervisor supervisor;
  final IActivityEventNotifier? _notifier;
  final AutoWalkController? _autoRecording;
  StreamSubscription<WalkSessionEvent>? _eventsSubscription;

  /// Hay una actividad en marcha o en pausa.
  bool get isActive => supervisor.isActive;

  @override
  bool get isSessionActive => supervisor.isActive;

  // ── Datos: los entrega el motor ───────────────────────────────────────

  @override
  Stream<Duration>? get elapsedStream => engine.elapsedStream;

  @override
  Duration? get elapsed => engine.elapsed;

  @override
  double? get distance => engine.distance;

  @override
  double? get caloriesBurned => engine.caloriesBurned;

  @override
  int? get steps => engine.steps;

  @override
  Coordinates? get startLocation => engine.startLocation;

  @override
  Coordinates? get currentLocation => engine.currentLocation;

  @override
  Stream<WalkSessionEvent> get sessionEvents => supervisor.events;

  @override
  WalkPauseReason get pauseReason => supervisor.pauseReason;

  // ── Órdenes: pasan por la supervisión para que conozca la intención ───

  @override
  Future<void> start() async {
    unawaited(_prepareNotifier()); // con la app visible, por si pide permiso
    // Modo automático: se suelta el podómetro antes de que el motor abra el suyo.
    await _autoRecording?.sessionStarted();
    _markEngine(automatic: false);
    try {
      await supervisor.start();
    } finally {
      // Sin sesión de usuario el motor no arranca: el modo automático retoma.
      if (!supervisor.isActive) await _autoRecording?.sessionEnded();
    }
  }

  /// Inicio por el modo automático. El controlador ya soltó el podómetro y dio
  /// la sesión por iniciada (por eso aquí no se le avisa: esperaría a su propia
  /// orden en curso). Devuelve true si de verdad quedó una actividad en marcha.
  Future<bool> startAutomatically() async {
    unawaited(_prepareNotifier());
    _markEngine(automatic: true);
    await supervisor.start(automatic: true);
    return supervisor.isActive;
  }

  @override
  void pause() => supervisor.pauseByUser();

  @override
  void resume() => supervisor.resumeByUser();

  @override
  Future<void> save() => _finishByUser(supervisor.save);

  @override
  Future<void> discard() => _finishByUser(supervisor.discard);

  // Al terminar a mano el modo automático retoma, pero esperando una pausa: la
  // persona suele seguir caminando y no debe iniciarse otra al instante.
  Future<void> _finishByUser(Future<void> Function() finish) async {
    final wasActive = supervisor.isActive;
    try {
      await finish();
    } finally {
      if (wasActive) await _autoRecording?.sessionEnded(requireCalm: true);
    }
  }

  // ── Modo automático ───────────────────────────────────────────────────

  // Le dice al motor cómo empezó la actividad (para etiquetarla al guardarla).
  // No cambia una actividad que ya está en marcha.
  void _markEngine({required bool automatic}) {
    if (supervisor.isActive) return;
    final target = engine;
    if (target is IAutoRecordedEngine) {
      (target as IAutoRecordedEngine).startedAutomatically = automatic;
    }
  }

  @override
  bool get automaticRecordingEnabled => _autoRecording?.isEnabled ?? false;

  @override
  Future<bool> setAutomaticRecording(bool enabled) async {
    final controller = _autoRecording;
    // Sin controlador no hay modo automático: apagarlo siempre "se cumple".
    if (controller == null) return !enabled;
    // Con la app visible (al activarlo desde Perfil): en iOS pide el permiso de
    // notificaciones, que es la única forma de avisar de las pausas y detenciones.
    if (enabled) unawaited(_prepareNotifier());
    await controller.setEnabled(enabled);
    return true;
  }

  @override
  void reset() => engine.reset();

  @override
  Future<void> stopAndSave() => engine.stopAndSave();

  void dispose() {
    _eventsSubscription?.cancel();
    unawaited(_autoRecording?.dispose());
    supervisor.dispose();
  }

  // ── Avisos ────────────────────────────────────────────────────────────

  Future<void> _prepareNotifier() async {
    try {
      await _notifier?.prepare();
    } catch (error) {
      debugPrint('Could not prepare activity notifications: $error');
    }
  }

  void _announce(WalkSessionEvent event) {
    // La supervisión detuvo la actividad sola: el modo automático retoma de
    // inmediato (la siguiente caminata abre una actividad nueva).
    if (event is WalkAutoStopped) unawaited(_autoRecording?.sessionEnded());

    final notifier = _notifier;
    if (notifier == null) return;
    // Un aviso que falle nunca debe afectar al registro de la actividad.
    unawaited(
      notifier.show(event).catchError((Object error) {
        debugPrint('Could not show activity notification: $error');
      }),
    );
  }
}
