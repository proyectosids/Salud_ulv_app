import 'dart:async';
import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_sample_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/services/activity_save_rules.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/step_counter.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/location_track_filter.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/step_fusion_tracker.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/hybrid_step_tracker.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/activity_distance.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/recent_movement.dart';
import 'package:uuid/uuid.dart';

// UC-202: además implementa IWalkSessionEngine, lo que la supervisión (pausa y
// detención automáticas por inactividad / medianoche) necesita del rastreador.
class WalkActivityUsecase
    implements
        IExerciseTrackUseCase,
        IStepTrackable,
        ILocationTrackable,
        IWalkSessionEngine,
        IAutoRecordedEngine {
  final IExerciseLocalRepo exerciseLocalRepo;
  final IActivitySampleRepo aerobicSampleRepo;
  final ICurrentUserSession currentUserSession;
  final IAnthropometricLocalRepo anthropometricRepo;

  final IAccelerometer accelerometerSensor;
  final IGeolocator geolocatorSensor;
  final IPlatformStepCounter platformStepCounter;
  final IStepCalibrationRepo stepCalibrationRepo;

  /// [clock] permite fijar la hora en las pruebas.
  WalkActivityUsecase(
    this.exerciseLocalRepo,
    this.aerobicSampleRepo,
    this.currentUserSession,
    this.anthropometricRepo,
    this.accelerometerSensor,
    this.geolocatorSensor,
    this.platformStepCounter,
    this.stepCalibrationRepo, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _timer = ExerciseTimer(clock: clock);

  // categoryID de Walk en ActivityCategory
  static const int _categoryID = ExerciseCategoryIds.walk;

  // CAMBIO (calorías por velocidad): ya no hay MET fijo (era 3.5), las calorías
  // salen de la distancia y el tiempo. CAMBIO (peso): ya no es siempre 70 kg.
  double _weightKg = defaultWeightKg;

  static const double _maximumWalkingSpeed = 3.2;
  final DateTime Function() _clock;
  final ExerciseTimer _timer;
  // CAMBIO (distancia): acumulado que nunca baja (GPS o, sin señal, pasos).
  final ActivityDistance _distance = ActivityDistance();
  int _stepsForDistance = 0;
  final RecentMovement _recent = RecentMovement();
  final StreamController<Duration> _metricsController =
      StreamController<Duration>.broadcast();

  static int _instanceCount = 0;
  final int _instanceId = ++_instanceCount;

  final StepDetector _stepCounter = StepDetector();
  final StepFusionTracker _stepFusion = StepFusionTracker();
  final HybridStepTracker _hybridSteps = HybridStepTracker();

  String? _activityID;
  String? _userUUID;
  DateTime date = DateTime.now().toUtc();

  // UC-202: la caminata la inició el modo automático (la marca el rastreador
  // supervisado antes de cada inicio).
  @override
  bool startedAutomatically = false;

  String get activityID {
    if (_activityID == null) {
      throw StateError('Activity has not started');
    }
    return _activityID!;
  }

  // Two-second local samples preserve enough geometry to reconstruct turns
  // while keeping database writes modest and independent from the API.
  static const Duration _snapshotInterval = Duration(seconds: 2);

  Timer? _snapshotTimer;
  bool _snapshotBusy = false;

  int _lastSnapshotSteps = 0;
  double _lastSnapshotDistance = 0.0;
  double _lastSnapshotElevation = 0.0;
  double _lastSnapshotCaloriesBurned = 0.0;
  Duration _lastSnapshotElapsed = Duration.zero;

  // UC-202: último total de pasos que reportó el podómetro del sistema, aun con
  // la actividad en pausa (así se detecta que la persona volvió a caminar).
  int _platformLiveSteps = 0;

  StreamSubscription? _accelSub;
  StreamSubscription<PlatformStepReading>? _platformStepSub;
  StreamSubscription<Duration>? _timerSub;

  @override
  Stream<Duration>? get elapsedStream => _metricsController.stream;

  @override
  Duration? get elapsed => _timer.elapsed;

  @override
  double? get distance {
    _distance.addGps(geolocatorSensor.distance);
    return _distance.total;
  }

  // CAMBIO (calorías por velocidad).
  @override
  double? get caloriesBurned => calculateCaloriesBySpeed(
    distanceMeters: distance ?? 0,
    elapsed: _timer.elapsed,
    weightKg: _weightKg,
    k: walkingOxygenPerMeterMinute,
  );

  /// Suma el avance del GPS y, sin señal confiable, los pasos nuevos × zancada.
  void _updateDistance() {
    _distance.addGps(geolocatorSensor.distance);
    final currentSteps = steps ?? 0;
    final newSteps = currentSteps - _stepsForDistance;
    _stepsForDistance = currentSteps;
    if (newSteps > 0 && !geolocatorSensor.hasReliableFix) {
      _distance.addEstimate(newSteps * _hybridSteps.estimatedStepLengthMeters);
    }
  }

  @override
  int? get steps {
    final gpsDistance = geolocatorSensor.distance;

    return _hybridSteps.resolve(
      distanceMeters: gpsDistance,
      walkingSpeedMetersPerSecond: geolocatorSensor.speed,
      motionState: !geolocatorSensor.hasReliableFix
          ? LocationMotionState.unavailable
          : geolocatorSensor.hasMovement
          ? LocationMotionState.moving
          : LocationMotionState.stationary,
    );
  }

  bool get isPaused => _timer.isPaused;

  // UC-202: hay una sesión iniciada (en marcha o en pausa). start() asigna la
  // suscripción al cronómetro y todo cierre (guardar, descartar) la libera.
  @override
  bool get isRunning => _timerSub != null;

  @override
  int get platformLiveSteps => _platformLiveSteps;

  @override
  Coordinates? get startLocation {
    final lat = geolocatorSensor.startLatitude;
    final lng = geolocatorSensor.startLongitude;
    if (lat == null || lng == null) return null;
    return Coordinates(latitude: lat, longitude: lng);
  }

  @override
  Coordinates? get currentLocation {
    // latitude/longitude arrancan en 0.0 hasta la primera lectura;
    // usa startLatitude como señal de que ya hay un fix real.
    if (geolocatorSensor.startLatitude == null) return null;
    return Coordinates(
      latitude: geolocatorSensor.latitude,
      longitude: geolocatorSensor.longitude,
    );
  }

  @override
  Future<void> start() async {
    // Los permisos se validan una sola vez en ExerciseTrackingBloc.
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return;

    try {
      final anthropometrics = await anthropometricRepo.getRecent(userUUID);
      _hybridSteps.configureHeightCm(anthropometrics?.height);
      _weightKg = weightForCalories(anthropometrics?.weight); // CAMBIO (peso)
    } catch (error) {
      // A missing/corrupt anthropometric record must never prevent tracking.
      _hybridSteps.configureHeightCm(null);
      _weightKg = defaultWeightKg;
      debugPrint('Could not load height for step estimation: $error');
    }

    try {
      final calibratedLength = await stepCalibrationRepo.loadStepLengthMeters(
        userUUID,
      );
      _hybridSteps.configureCalibratedStepLengthMeters(calibratedLength);
    } catch (error) {
      debugPrint('Could not load step calibration: $error');
    }

    // 2. Estado limpio
    _activityID = const Uuid().v4().toUpperCase();
    _userUUID = userUUID;
    // UC-202: la fecha es la del inicio de ESTA actividad. Antes se fijaba al
    // crear el motor, y con el motor viviendo todo el día en el servicio todas
    // las caminatas habrían quedado con la misma hora.
    date = _clock().toUtc();
    debugPrint('WalkID: $activityID');

    _platformLiveSteps = 0; // UC-202
    _distance.reset();
    _stepsForDistance = 0;
    _recent.reset();
    _stepCounter.reset();
    _stepFusion.reset();
    _hybridSteps.reset();
    _lastSnapshotSteps = 0;
    _lastSnapshotDistance = 0.0;
    _lastSnapshotElevation = 0.0;
    _lastSnapshotCaloriesBurned = 0.0;
    _lastSnapshotElapsed = Duration.zero;

    // 3. Crear la fila en BD
    await exerciseLocalRepo.setIDs(activityID, userUUID, _categoryID, date);

    await geolocatorSensor.start(
      1,
      4,
      1,
      maxExpectedSpeed: _maximumWalkingSpeed,
    );
    await accelerometerSensor.start();

    _platformStepSub = platformStepCounter.sessionSteps.listen(
      (reading) {
        _platformLiveSteps = reading.liveSteps; // UC-202
        if (_timer.isPaused) {
          _hybridSteps.discardPlatformReading(reading);
          return;
        }
        _hybridSteps.updatePlatformReading(reading);
        _updateDistance();
        _metricsController.add(_timer.elapsed);
      },
      onError: (Object error, StackTrace stackTrace) {
        // Some devices do not expose a native pedometer. GPS and the
        // accelerometer remain active as transparent fallbacks.
        _hybridSteps.markPlatformUnavailable();
        debugPrint('Native step counter unavailable: $error');
      },
    );

    await _timerSub?.cancel();
    _timerSub = _timer.stream.listen((elapsed) {
      _updateDistance();
      _metricsController.add(elapsed);
    });

    // CAMBIO (pasos): sin recortar las lecturas; el detector necesita las 50 por
    // segundo que ahora entrega el sensor.
    _accelSub = accelerometerSensor.magnitude.listen((raw) {
      final now = DateTime.now();
      final candidate = _stepCounter.update(raw!, timestamp: now);
      if (!candidate) return;

      final motionState = !geolocatorSensor.hasReliableFix
          ? LocationMotionState.unavailable
          : geolocatorSensor.hasMovement
          ? LocationMotionState.moving
          : LocationMotionState.stationary;
      final result = _stepFusion.addCandidate(
        timestamp: now,
        motionState: motionState,
        detectorConfidence: _stepCounter.confidence,
      );
      if (result.confirmedSteps > 0) {
        _hybridSteps.addAccelerometerSteps(result.confirmedSteps);
        _updateDistance();
        _metricsController.add(_timer.elapsed);
      }
    });

    _timer.start();
    _startSnapshotTimer();
  }

  @override
  void pause() {
    _timer.pause();
    geolocatorSensor.pause();
    accelerometerSensor.pause();
    _accelSub?.pause();
    _snapshotTimer?.cancel();
  }

  @override
  void resume() {
    geolocatorSensor.resume();
    _distance.closeSegment(); // CAMBIO (pausa)
    accelerometerSensor.resume();
    _accelSub?.resume();
    _timer.resume();
    _startSnapshotTimer();
  }

  @override
  void reset() {
    // Cancelar el timer primero para que un tick tardío no lea valores reseteados.
    _snapshotTimer?.cancel();
    _snapshotTimer = null;

    accelerometerSensor.reset();
    geolocatorSensor.reset();
    _platformStepSub?.cancel();
    _platformStepSub = null;
    _timerSub?.cancel();
    _timerSub = null;
    _timer.reset();
    _platformLiveSteps = 0; // UC-202
    _distance.reset();
    _stepsForDistance = 0;
    _recent.reset();
    _stepCounter.reset();
    _stepFusion.reset();
    _hybridSteps.reset();
    _lastSnapshotSteps = 0;
    _lastSnapshotDistance = 0.0;
    _lastSnapshotElevation = 0.0;
    _lastSnapshotCaloriesBurned = 0.0;
    _lastSnapshotElapsed = Duration.zero;
  }

  // ---------------------------------------------------------------------------
  // STOP / DISCARD
  // ---------------------------------------------------------------------------
  Future<void> _stopEverything() async {
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
    _timer.stop();
    geolocatorSensor.stop();
    accelerometerSensor.stop();
    await _accelSub?.cancel();
    _accelSub = null;
    await _platformStepSub?.cancel();
    _platformStepSub = null;
    await _timerSub?.cancel();
    _timerSub = null;
  }

  @override
  Future<void> stopAndSave() async {
    await _stopEverything();
    reset();
  }

  @override
  Future<void> discard() async {
    await _stopEverything();

    // Nada que borrar si start() nunca llegó a crear la fila.
    final id = _activityID;
    if (id != null) {
      try {
        final userUUID =
            _userUUID ?? await currentUserSession.getCurrentUserUUID();
        if (userUUID != null) {
          await exerciseLocalRepo.delete(userUUID, id);
        }
        await aerobicSampleRepo.delete(id);
        debugPrint('cleanup successful ');
      } catch (e) {
        debugPrint('discard() cleanup failed: $e');
      }
    }

    reset();
  }

  @override
  Future<void> save() async {
    await _takeSnapshot();
    pause();

    final currentElapsed = elapsed;
    final currentSteps = steps;

    // CAMBIO: la regla vive en activity_save_rules.dart (la usa también la
    // pantalla de actividades).
    if (currentElapsed == null ||
        currentSteps == null ||
        !isActivitySavable(
          categoryID: _categoryID,
          elapsed: currentElapsed,
          steps: currentSteps,
        )) {
      await discard();
      throw ExerciseValidationException(
        'No es posible guardar actividades menores a 10 segundos o sin pasos realizados',
      );
    }

    final sampleData = await aerobicSampleRepo.getSamples(activityID);
    if (sampleData == null || sampleData.isEmpty) {
      await discard();
      throw ExerciseValidationException(
        'No hay datos suficientes para guardar esta actividad',
      );
    }

    final elevationList = sampleData
        .map((sample) => sample.elevation)
        .whereType<double>()
        .toList();

    debugPrint('Making walk class');

    final currentDistance = distance ?? 0;
    final walkData = Walk(
      activityID: activityID,
      duration: currentElapsed,
      distance: currentDistance,
      caloriesBurned: caloriesBurned,
      elevationGain: elevationList.isEmpty
          ? 0
          : totalElevationGain(elevationList),
      avgCadence: calculateStepsPerMinute(currentSteps, currentElapsed),
      // CAMBIO (ritmo): tiempo total / distancia total (antes la media de los
      // ritmos de las muestras, incluidos los ceros).
      avgPace: calculatePace(currentElapsed, currentDistance),
      steps: currentSteps,
      // CAMBIO (avgSteps): pasos por minuto de la actividad.
      avgSteps: calculateStepsPerMinute(currentSteps, currentElapsed),
      registeredAt: date,
      isAutomatic: startedAutomatically, // UC-202
    );

    debugPrint('Saving walk: ${walkData.steps}');

    await exerciseLocalRepo.save(walkData);
    if (_hybridSteps.hasSessionCalibration) {
      try {
        await stepCalibrationRepo.saveStepLengthMeters(
          _userUUID!,
          _hybridSteps.estimatedStepLengthMeters,
        );
      } catch (error) {
        // Calibration is an optional enhancement and must never prevent an
        // otherwise valid activity from being saved.
        debugPrint('Could not save step calibration: $error');
      }
    }
    await stopAndSave();
  }

  void _startSnapshotTimer() {
    debugPrint('Starting snapshot timer for instance $_instanceId');
    _snapshotTimer?.cancel();
    _snapshotTimer = Timer.periodic(_snapshotInterval, (_) => _takeSnapshot());
  }

  Future<void> _takeSnapshot() async {
    if (_snapshotBusy || _activityID == null) return;

    _updateDistance();
    final currentElapsed = elapsed;
    final currentSteps = steps;
    final currentDistance = distance;
    final currentPosition = currentLocation;
    if (currentElapsed == null ||
        currentSteps == null ||
        currentDistance == null ||
        currentPosition == null) {
      return;
    }

    final interval = currentElapsed - _lastSnapshotElapsed;
    if (interval.inMilliseconds <= 0) return;

    _snapshotBusy = true;
    try {
      final currentElevation = geolocatorSensor.elevation;

      final currentCalories = caloriesBurned ?? 0;

      // Deltas respecto a los acumulados previos
      final stepsDelta = currentSteps - _lastSnapshotSteps;
      final distanceDelta = currentDistance - _lastSnapshotDistance;
      final elevationDelta = currentElevation - _lastSnapshotElevation;
      final caloriesDelta = currentCalories - _lastSnapshotCaloriesBurned;

      // Tasas del intervalo
      final cadence = calculateCadence(stepsDelta, interval);
      // CAMBIO (ritmo): sobre los últimos 15 s; en 2 s el GPS avanza a saltos y
      // daba ritmos falsos.
      _recent.add(currentElapsed, currentDistance);
      final pace = geolocatorSensor.hasMovement
          ? calculatePace(_recent.duration, _recent.distanceMeters)
          : 0.0;
      final currentSpeed = geolocatorSensor.speed;

      final snapshotData = WalkActivitySample(
        activityID: activityID,
        timestampMs: currentElapsed,
        steps: stepsDelta,
        distance: distanceDelta,
        calories: caloriesDelta,
        elevation: elevationDelta,
        cadence: cadence,
        pace: pace,
        speed: currentSpeed,
        heartRate: 0,
        latitude: currentPosition.latitude,
        longitude: currentPosition.longitude,
      );

      await aerobicSampleRepo.save(snapshotData);

      _lastSnapshotSteps = currentSteps;
      _lastSnapshotDistance = currentDistance;
      _lastSnapshotElevation = currentElevation;
      _lastSnapshotCaloriesBurned = currentCalories;
      _lastSnapshotElapsed = currentElapsed;

      debugPrint(
        'Snapshot saved: activityID=$activityID steps=$stepsDelta '
        'distance=$distanceDelta calories=$caloriesDelta '
        'cadence=$cadence pace=$pace speed=$currentSpeed '
        'elapsed=$currentElapsed',
      );
    } catch (e, st) {
      // Un snapshot fallido nunca debe tumbar la sesión de tracking.
      debugPrint('Snapshot failed: $e\n$st');
    } finally {
      _snapshotBusy = false;
    }
  }
}
