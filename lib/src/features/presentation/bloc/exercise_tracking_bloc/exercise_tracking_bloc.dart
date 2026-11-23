import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/services/background_service.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';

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
  ExerciseType _selectedType;

  ExerciseType get selectedType => _selectedType;
  IExerciseTrackUseCase get usecase => usecases[_selectedType]!;

  ExerciseTrackingBloc({
    required this.usecases,
    required this.permissionService,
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
  }

  // Helpers para no repetir los getters opcionales del use case.
  int? get _steps =>
      usecase is IStepTrackable ? (usecase as IStepTrackable).steps : null;

  double? get _speed =>
      usecase is ISpeedTrackable ? (usecase as ISpeedTrackable).speed : null;

  // UC-203: calorías (kcal) acumuladas de la actividad en curso.
  double? get _calories => usecase.caloriesBurned;

  /// Menos de este tiempo la cadencia es ruido (pocos pasos / poco tiempo).
  static const _minSecondsForCadence = 10;

  // UC-203: cadencia promedio en pasos/min. Null si la actividad no cuenta
  // pasos (ciclismo) o si aún es muy pronto para que sea confiable.
  double? _cadenceFor(Duration elapsed) {
    final steps = _steps;
    if (steps == null || elapsed.inSeconds < _minSecondsForCadence) return null;
    return calculateStepsPerMinute(steps, elapsed);
  }

  ILocationTrackable? get _location =>
      usecase is ILocationTrackable ? usecase as ILocationTrackable : null;

  void _onSelectType(
    SelectExerciseTypeEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) {
    // No se puede cambiar de ejercicio con una actividad en curso/pausada.
    if (state is ActiveExerciseState) return;

    _selectedType = event.type;
    emit(ExerciseInitial(selectedType: _selectedType));
  }

  Future<void> _onStart(
    StartExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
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
      await startBackgroundService();
      await usecase.start();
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

    await emit.forEach<Duration>(
      usecase.elapsedStream!,
      onData: (elapsed) {
        _publishNotification(elapsed);
        return TrackingExercise(
          selectedType: _selectedType,
          distance: usecase.distance,
          steps: _steps,
          speed: _speed,
          caloriesBurned: _calories,
          cadence: _cadenceFor(elapsed),
          timeElapsed: elapsed,
          startLocation: _location?.startLocation,
          currentLocation: _location?.currentLocation,
        );
      },
    );
  }

  // UC-203: manda a la notificación del servicio los datos de la actividad
  // (tipo, distancia, tiempo y, según la actividad, pasos / ritmo / velocidad)
  // para consultarlos sin abrir
  // la app. Un fallo aquí nunca debe interrumpir el registro de la actividad.
  void _publishNotification(Duration elapsed) {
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
        ),
      );
    } catch (e) {
      debugPrint('Notification update failed: $e');
    }
  }

  void _onPause(PauseExerciseEvent event, Emitter<ExerciseTrackingState> emit) {
    usecase.pause();
    pauseExerciseTracking();
    // UC-203: la notificación pasa a "En pausa" con los datos al momento de pausar.
    _publishNotification(usecase.elapsed ?? Duration.zero);

    emit(
      ExercisePaused(
        selectedType: _selectedType,
        distance: usecase.distance,
        steps: _steps,
        speed: _speed,
        caloriesBurned: _calories,
        cadence: _cadenceFor(usecase.elapsed!),
        timeElapsed: usecase.elapsed!,
        startLocation: _location?.startLocation,
        currentLocation: _location?.currentLocation,
      ),
    );
  }

  Future<void> _onResume(
    ResumeExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    usecase.resume();
    startExerciseTracking();

    emit(
      TrackingExercise(
        selectedType: _selectedType,
        distance: usecase.distance,
        steps: _steps,
        speed: _speed,
        caloriesBurned: _calories,
        cadence: _cadenceFor(usecase.elapsed!),
        timeElapsed: usecase.elapsed!,
        startLocation: _location?.startLocation,
        currentLocation: _location?.currentLocation,
      ),
    );

    await _startTracking(emit);
  }

  Future<void> _onSave(
    SaveExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    try {
      final endLocation = _location?.currentLocation;

      await usecase.save();

      if (endLocation != null) {
        emit(
          ExerciseSaved(selectedType: _selectedType, endLocation: endLocation),
        );
      }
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
      finishExercise();
    }
  }

  Future<void> _onDiscard(
    DiscardExerciseEvent event,
    Emitter<ExerciseTrackingState> emit,
  ) async {
    usecase.discard();
    finishExercise();

    emit(ExerciseDiscarded(selectedType: selectedType));
    emit(ExerciseInitial(selectedType: _selectedType));
  }
}
