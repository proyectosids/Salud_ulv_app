import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercise_summaries.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/models/streak.dart'; // UC-209
import 'package:salud_ulv_app/src/core/models/walk_session.dart'; // UC-202
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';

// General structure to the exercise tracking
abstract class IExerciseTrackUseCase {
  Stream<Duration>? get elapsedStream;
  double? get distance;
  Duration? get elapsed;
  double? get caloriesBurned;

  Future<void> start();
  void pause();
  void resume();
  Future<void> save();
  void reset();
  void stopAndSave();
  void discard();
}

abstract class IStepTrackable {
  int? get steps;
}

abstract class ISpeedTrackable {
  double? get speed;
}

abstract class ILocationTrackable {
  Coordinates? get startLocation;
  Coordinates? get currentLocation; // Like the end position
}

// ── UC-202 · caminata supervisada (pausa / detención automáticas) ──────────

/// Lo que la supervisión necesita del rastreador real de la caminata.
abstract class IWalkSessionEngine
    implements IExerciseTrackUseCase, IStepTrackable, ILocationTrackable {
  /// true mientras hay una sesión iniciada (en marcha o en pausa).
  bool get isRunning;

  /// Pasos acumulados que reporta el podómetro del sistema; se actualizan
  /// también con la actividad en pausa (así se nota que la persona volvió a
  /// caminar).
  int get platformLiveSteps;

  // La supervisión necesita esperar a que terminen.
  @override
  Future<void> discard();
  @override
  Future<void> stopAndSave();
}

/// Rastreador que puede pausarse, reanudarse o detenerse por su cuenta. La
/// pantalla se suscribe para reflejar esos cambios.
abstract class IAutoSessionTrackable {
  Stream<WalkSessionEvent> get sessionEvents;
  WalkPauseReason get pauseReason;

  /// UC-202 · Fase 2: hay una actividad en marcha o en pausa. La pantalla lo
  /// consulta al crearse, porque en modo automático la caminata pudo iniciarse
  /// sola antes de que existiera.
  bool get isSessionActive;
}

/// UC-202 · Fase 2: rastreador que puede iniciar caminatas por sí solo (modo
/// automático). Perfil > Ejercicios lo activa y desactiva por aquí, sin saber
/// si el motor vive en el servicio de Android o en la propia app (iOS).
abstract class IAutoRecordable {
  /// El modo automático está activo y atento al movimiento.
  bool get automaticRecordingEnabled;

  /// Activa o desactiva la detección de movimiento. Devuelve false si no pudo
  /// aplicarse (p. ej. el servicio en segundo plano no respondió).
  Future<bool> setAutomaticRecording(bool enabled);
}

/// UC-202: motor que guarda si la caminata la inició el modo automático, para
/// etiquetarla ("Automática" / "Manual") en el historial.
abstract class IAutoRecordedEngine {
  set startedAutomatically(bool value);
}

/// Rastreador cuyo motor vive fuera de la interfaz (el servicio en segundo
/// plano de Android). La interfaz solo lo controla a distancia, así que:
///  • no publica la notificación (la publica el propio servicio), y
///  • al abrirse debe preguntarle si ya hay una actividad en curso.
abstract class IBackgroundHostedTracker {
  /// Estado actual de la actividad, o null si no hay ninguna en curso.
  Future<WalkSessionSnapshot?> restore();
}

// Structures for a shared use case, all for physical activities






abstract class IGetRecentExerciseUseCase {
  Future<IPhysicalActivity?> execute();
}

abstract class IGetRecentSamplesUseCase {
  Future<List<IActivitySample>?> execute();
}

abstract class IGetSamplesUseCase {
  Future<List<IActivitySample>?> execute(String activityID);
}

/// UC-209: racha de días con actividad y resumen de la semana, solo local.
abstract class IGetStreakUseCase {
  Future<StreakSummary> execute();
}

/// Home: la última actividad guardada de cada ejercicio, la más nueva primero.
abstract class IGetRecentActivitiesUseCase {
  Future<List<IPhysicalActivity>> execute();
}

abstract class IGetAllExerciseUseCase {
  Future<List<IPhysicalActivity>?> execute();
}

abstract class IGetALlByFieldExerciseUseCase {
  Future<List<IPhysicalActivity>?> execute(String field);
}

abstract class IGetExerciseSummary {
  Future<IExerciseSummary?> execute(SummaryPeriod period);
}

/// UC-402: envía las actividades y borrados pendientes; false si algo falló.
abstract class ISyncActivitiesUseCase {
  Future<bool> execute();
}
