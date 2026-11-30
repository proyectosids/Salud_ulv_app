import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/services/background_service.dart';
import 'package:salud_ulv_app/src/features/services/exercise_activity_gate.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';

// UC-202: cambios de este archivo
//  • SyncExerciseEvent: al abrir la app, retoma una actividad que sigue en el
//    servicio en segundo plano (Android) aunque la app se hubiera cerrado.
//  • ExerciseSessionChangedEvent: refleja las pausas / reanudaciones /
//    detenciones automáticas (por inactividad o a medianoche).
//  • El seguimiento del cronómetro se abre una sola vez por tipo de ejercicio
//    (antes cada reanudación abría otro y los avisos se duplicaban).
//  • Si el motor vive en el servicio, la notificación la publica el servicio.
//  • Los estados activos se arman en _tracking / _paused (antes se repetían).
//  • Fase 2 (modo automático): la caminata puede iniciarse sola. WalkAutoStarted
//    la refleja en pantalla; SyncExerciseEvent también retoma una caminata
//    automática local (iOS) que ya existía cuando se creó el bloc; y la
//    compuerta de actividad (opcional) le dice al modo automático de iOS si hay
//    otra actividad en curso para no iniciar una caminata encima.
//
// Arranque del servicio: iniciar ahora espera a que el servicio responda, así
// que mientras dura (_starting) se ignoran otro "iniciar" y el cambio de
// ejercicio.

enum ExerciseType { walk, running, cycling }

extension ExerciseTypeX on ExerciseType {
  String get label => switch (this) {
    ExerciseType.walk => 'Caminata',
    ExerciseType.running => 'Running',
    ExerciseType.cycling => 'Ciclismo',
  };

  IconData get icon => switch (this) {
    ExerciseType.walk => Icons.directions_walk_rounded,
    ExerciseType.running => Icons.directions_run_rounded,
    ExerciseType.cycling => Icons.directions_bike_rounded,
  };
}

class ExerciseTrackingBloc
    extends Bloc<ExerciseTrackingEvent, ExerciseTrackingState> {
  final Map<ExerciseType, IExerciseTrackUseCase> usecases;
  final IExercisePermissionService permissionService;

  /// UC-202 · Fase 2: se mantiene al día con "hay una actividad activa en
  /// pantalla" para el modo automático de iOS. Opcional.
  final ExerciseActivityGate? activityGate;
  ExerciseType _selectedType;

  ExerciseType get selectedType => _selectedType;
  IExerciseTrackUseCase get usecase => usecases[_selectedType]!;

  // UC-202
  final List<StreamSubscription<WalkSessionEvent>> _sessionSubscriptions = [];
  final Set<ExerciseType> _forwardingElapsed = {};

  /// Recorrido de una actividad retomada al reabrir la app; se mantiene en los
  /// estados hasta que la actividad termina para que la pantalla lo redibuje.
  List<Coordinates>? _restoredRoute;

  /// Hay un inicio en marcha (permisos, servicio y rastreador).
  bool _starting = false;

  ExerciseTrackingBloc({
    required this.usecases,
    required this.permissionService,
    this.activityGate,
    ExerciseType initialType = ExerciseType.walk,
  }) : _selectedType = initialType,
       super(ExerciseInitial(selectedType: initialType)) {
    on<SelectExerciseTypeEvent>(_onSelectType);
    on<StartExerciseEvent>(_onStart);
    on<OpenExercisePermissionSettingsEvent>(_onOpenPermissionSettings);
    on<PauseExerciseEvent>(_onPause);
    on<ResumeExerciseEvent>(_onResume);
    on<SaveExerciseEvent>(_onSave);
    on<DiscardExerciseEvent>(_onDiscard);
    on<SyncExerciseEvent>(_onSync); // UC-202
    on<ExerciseSessionChangedEvent>(_onSessionChanged); // UC-202

    // UC-202: los rastreadores con supervisión avisan de sus cambios
    // automáticos; se vuelven eventos del bloc para emitir el estado.
    for (final entry in usecases.entries) {
      final tracker = entry.value;
      if (tracker is IAutoSessionTrackable) {
        _sessionSubscriptions.add(
          (tracker as IAutoSessionTrackable).sessionEvents.listen(
            (change) => add(ExerciseSessionChangedEvent(entry.key, change)),
          ),
        );
      }
    }
  }

  // Helpers para no repetir los getters opcionales del use case.
  int? get _steps =>
      usecase is IStepTrackable ? (usecase as IStepTrackable).steps : null;

  double? get _speed =>
      usecase is ISpeedTrackable ? (usecase as ISpeedTrackable).speed : null;

  // UC-203: calorías (kcal) acumuladas de la actividad en curso.
  double? get _calories => usecase.caloriesBurned;

  // UC-203: cadencia promedio en pasos/min. Null si la actividad no cuenta
  // pasos (ciclismo) o si aún es muy pronto para que sea confiable. UC-202: el
  // cálculo se movió a averageCadence() porque el servicio lo necesita también.
  double? _cadenceFor(Duration elapsed) =>
      averageCadence(steps: _steps, elapsed: elapsed);

  ILocationTrackable? get _location =>
      usecase is ILocationTrackable ? usecase as ILocationTrackable : null;

  // UC-202: la pausa la hizo la supervisión por falta de movimiento.
  bool get _pausedForInactivity {
    final tracker = usecase;
    return tracker is IAutoSessionTrackable &&
        (tracker as IAutoSessionTrackable).pauseReason ==
            WalkPauseReason.inactivity;
  }

  TrackingExercise _tracking(Duration elapsed) => TrackingExercise(
    selectedType: _selectedType,
    distance: usecase.distance,
    steps: _steps,
    speed: _speed,
    caloriesBurned: _calories,
    cadence: _cadenceFor(elapsed),
    timeElapsed: elapsed,
    startLocation: _location?.startLocation,
    currentLocation: _location?.currentLocation,
    restoredRoute: _restoredRoute,
  );

  ExercisePaused _paused(Duration elapsed) => ExercisePaused(
    selectedType: _selectedType,
    distance: usecase.distance,
    steps: _steps,
    speed: _speed,
    caloriesBurned: _calories,
    cadence: _cadenceFor(elapsed),
    timeElapsed: elapsed,
    startLocation: _location?.startLocation,
    currentLocation: _location?.currentLocation,
    restoredRoute: _restoredRoute,
    pausedForInactivity: _pausedForInactivity,
  );

  void _onSelectType(
    SelectExerciseTypeEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) {
    // No se puede cambiar de ejercicio con una actividad en curso/pausada.
    if (_starting || state is ActiveExerciseState) return;

    _selectedType = event.type;
    emit(ExerciseInitial(selectedType: _selectedType));
  }

  Future<void> _onStart(
    StartExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    if (_starting || state is ActiveExerciseState) return;
    _starting = true;
    try {
      await _start(emit);
    } finally {
      _starting = false;
    }
  }

  Future<void> _start(Emitter<ExerciseTrackingState> emit) async {
    final permission = await permissionService.requestWhenNeeded();
    if (!permission.isGranted) {
      emit(
        ExercisePermissionsDenied(
          selectedType: _selectedType,
          issue: permission.issue,
          message: permission.message,
          canOpenSettings: permission.canOpenSettings,
        ),
      );
      return;
    }

    try {
      _restoredRoute = null; // UC-202: una actividad nueva no hereda ruta
      await startBackgroundService();
      await usecase.start();
      // El seguimiento del cronómetro no termina: se libera aquí.
      _starting = false;
      await _startTracking(emit);
    } catch (error, stackTrace) {
      debugPrint('Exercise start failed: $error\n$stackTrace');
      finishExercise();
      emit(
        ExerciseError(
          selectedType: _selectedType,
          message: 'No se pudo iniciar el registro de la actividad.',
        ),
      );
      emit(ExerciseInitial(selectedType: _selectedType));
    }
  }

  Future<void> _onOpenPermissionSettings(
    OpenExercisePermissionSettingsEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    final current = state;
    if (current is! ExercisePermissionsDenied || !current.canOpenSettings) {
      return;
    }
    await permissionService.openSettingsFor(current.issue);
  }

  Future<void> _startTracking(Emitter<ExerciseTrackingState> emit) async {
    startExerciseTracking();
    await _forwardElapsed(emit);
  }

  // UC-202: convierte el cronómetro del rastreador en estados. Se abre una sola
  // vez por tipo de ejercicio y sigue vivo entre pausas y reanudaciones (el
  // flujo del rastreador nunca se cierra), así que no hace falta abrir otro.
  Future<void> _forwardElapsed(Emitter<ExerciseTrackingState> emit) async {
    final type = _selectedType;
    if (!_forwardingElapsed.add(type)) return;

    try {
      await emit.forEach<Duration>(
        usecase.elapsedStream!,
        onData: (elapsed) {
          _publishNotification(elapsed);
          return _tracking(elapsed);
        },
      );
    } finally {
      _forwardingElapsed.remove(type);
    }
  }

  // UC-203: manda a la notificación del servicio los datos de la actividad
  // (tipo, distancia, tiempo y, según la actividad, pasos / ritmo / velocidad)
  // para consultarlos sin abrir
  // la app. Un fallo aquí nunca debe interrumpir el registro de la actividad.
  // UC-202: si el motor vive en el servicio, es el servicio quien la publica.
  void _publishNotification(Duration elapsed) {
    if (usecase is IBackgroundHostedTracker) return;

    try {
      updateExerciseNotification(
        ExerciseNotificationData(
          activity: switch (_selectedType) {
            ExerciseType.walk => NotificationActivity.walk,
            ExerciseType.running => NotificationActivity.running,
            ExerciseType.cycling => NotificationActivity.cycling,
          },
          distanceMeters: usecase.distance ?? 0,
          elapsedSeconds: elapsed.inSeconds,
          steps: _steps,
          currentSpeedMetersPerSecond: _speed,
          caloriesBurned: _calories,
          cadence: _cadenceFor(elapsed),
          pauseReason: _pausedForInactivity
              ? WalkPauseReason.inactivity
              : WalkPauseReason.none,
        ),
      );
    } catch (e) {
      debugPrint('Notification update failed: $e');
    }
  }

  void _onPause(PauseExerciseEvent event, Emitter<ExerciseTrackingState> emit) {
    usecase.pause();
    pauseExerciseTracking();
    final elapsed = usecase.elapsed ?? Duration.zero;
    // UC-203: la notificación pasa a "En pausa" con los datos al momento de pausar.
    _publishNotification(elapsed);

    emit(_paused(elapsed));
  }

  Future<void> _onResume(
    ResumeExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    usecase.resume();
    startExerciseTracking();

    emit(_tracking(usecase.elapsed ?? Duration.zero));

    await _forwardElapsed(emit);
  }

  Future<void> _onSave(
    SaveExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    try {
      final endLocation = _location?.currentLocation;

      await usecase.save();

      // CAMBIO: siempre se avisa del guardado (con o sin GPS): la pantalla de
      // resumen lo espera para abrir la imagen para compartir.
      emit(
        ExerciseSaved(selectedType: _selectedType, endLocation: endLocation),
      );
      emit(ExerciseInitial(selectedType: _selectedType));
    } on ExerciseValidationException catch (e) {
      emit(ExerciseError(selectedType: _selectedType, message: e.message));
      emit(ExerciseInitial(selectedType: _selectedType));
    } catch (e, st) {
      debugPrint('Save failed: $e\n$st');
      emit(
        ExerciseError(
          selectedType: _selectedType,
          message: 'No se pudo guardar la actividad',
        ),
      );
      emit(ExerciseInitial(selectedType: _selectedType));
    } finally {
      _restoredRoute = null; // UC-202
      finishExercise();
    }
  }

  Future<void> _onDiscard(
    DiscardExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    usecase.discard();
    _restoredRoute = null; // UC-202
    finishExercise();

    emit(ExerciseDiscarded(selectedType: selectedType));
    emit(ExerciseInitial(selectedType: _selectedType));
  }

  // UC-202: la app se abrió. Si el motor vive en el servicio (Android) puede
  // haber una caminata en marcha —iniciada antes de cerrar la app, o que
  // siguió sola con la app cerrada—: se retoma en pantalla tal como está.
  Future<void> _onSync(
    SyncExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    for (final entry in usecases.entries) {
      final tracker = entry.value;

      if (tracker is! IBackgroundHostedTracker) {
        // UC-202 · Fase 2: en iOS el motor vive en la app y, en modo automático,
        // la caminata pudo iniciarse sola antes de que existiera este bloc.
        if (tracker is IAutoSessionTrackable &&
            (tracker as IAutoSessionTrackable).isSessionActive &&
            state is! ActiveExerciseState) {
          _selectedType = entry.key;
          _restoredRoute = null;
          final elapsed = tracker.elapsed ?? Duration.zero;
          emit(
            (tracker as IAutoSessionTrackable).pauseReason ==
                    WalkPauseReason.none
                ? _tracking(elapsed)
                : _paused(elapsed),
          );
          await _forwardElapsed(emit);
          return;
        }
        continue;
      }

      final snapshot = await (tracker as IBackgroundHostedTracker).restore();
      if (snapshot == null) continue;
      // Mientras se esperaba la respuesta la persona pudo iniciar algo.
      if (state is ActiveExerciseState) return;

      _selectedType = entry.key;
      _restoredRoute = snapshot.route;
      final elapsed = snapshot.elapsed;
      emit(
        snapshot.phase == WalkSessionPhase.paused
            ? _paused(elapsed)
            : _tracking(elapsed),
      );
      await _forwardElapsed(emit);
      return;
    }
  }

  // UC-202: la supervisión cambió el estado sin que nadie tocara nada.
  Future<void> _onSessionChanged(
    ExerciseSessionChangedEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    // UC-202 · Fase 2: la caminata se inició sola (modo automático). Se muestra
    // aunque la pantalla estuviera en otro ejercicio, salvo que ya haya una
    // actividad en pantalla (p. ej. la persona la inició a mano al mismo tiempo).
    if (event.change is WalkAutoStarted) {
      if (state is ActiveExerciseState) return;
      _selectedType = event.type;
      _restoredRoute = null;
      emit(_tracking(usecase.elapsed ?? Duration.zero));
      await _forwardElapsed(emit);
      return;
    }

    if (event.type != _selectedType) return;

    switch (event.change) {
      case WalkAutoStarted():
        break; // ya atendido arriba
      case WalkAutoPaused():
        if (state is! ActiveExerciseState) return;
        emit(_paused(usecase.elapsed ?? Duration.zero));

      case WalkAutoResumed():
        if (state is! ActiveExerciseState) return;
        emit(_tracking(usecase.elapsed ?? Duration.zero));
        await _forwardElapsed(emit);

      case final WalkAutoStopped stopped:
        _restoredRoute = null;
        final notice = walkEventMessage(stopped);
        emit(
          ExerciseAutoStopped(
            selectedType: _selectedType,
            saved: stopped.saved,
            message: notice == null
                ? 'La actividad se detuvo'
                : '${notice.title}. ${notice.body}',
          ),
        );
        // Con el motor en el servicio, es él quien se cierra: la app puede
        // estar cerrada y el servicio aún debe dejar el aviso final.
        if (usecase is! IBackgroundHostedTracker) finishExercise();
        emit(ExerciseInitial(selectedType: _selectedType));
    }
  }

  // UC-202 · Fase 2: la compuerta de actividad sigue a cada cambio de estado.
  @override
  void onChange(Change<ExerciseTrackingState> change) {
    super.onChange(change);
    activityGate?.setBusy(change.nextState is ActiveExerciseState);
  }

  @override
  Future<void> close() async {
    for (final subscription in _sessionSubscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
