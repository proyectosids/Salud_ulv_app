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
import 'package:salud_ulv_app/src/core/services/motion_tracking/recent_movement.dart';
import 'package:uuid/uuid.dart';

class CyclingActivityUsecase
    implements IExerciseTrackUseCase, ISpeedTrackable, ILocationTrackable {
  final IExerciseLocalRepo exerciseLocalRepo;
  final IActivitySampleRepo aerobicSampleRepo;
  final ICurrentUserSession currentUserSession;
  final IAnthropometricLocalRepo anthropometricRepo; // CAMBIO (peso)

  final IGeolocator geolocatorSensor;

  /// [clock] permite fijar la hora en las pruebas.
  CyclingActivityUsecase(
    this.exerciseLocalRepo,
    this.aerobicSampleRepo,
    this.currentUserSession,
    this.anthropometricRepo,
    this.geolocatorSensor, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _timer = ExerciseTimer(clock: clock);

  static const int _categoryID = ExerciseCategoryIds.cycling;

  // CAMBIO (calorías por velocidad): el MET ya no es fijo (era 8.0), sale de la
  // velocidad de cada tramo. CAMBIO (peso): ya no es siempre 70 kg.
  double _weightKg = defaultWeightKg;
  final CyclingCalories _calories = CyclingCalories();
  final RecentMovement _recent = RecentMovement();
  StreamSubscription<Duration>? _timerSub;

  final DateTime Function() _clock;
  final ExerciseTimer _timer;

  static int _instanceCount = 0;
  final int _instanceId = ++_instanceCount;

  String? _activityID;
  String? _userUUID;
  DateTime date = DateTime.now().toUtc();

  String get activityID {
    if (_activityID == null) {
      throw StateError('Activity has not started');
    }
    return _activityID!;
  }

  static const Duration _snapshotInterval = Duration(seconds: 5);

  Timer? _snapshotTimer;
  bool _snapshotBusy = false;
  double _lastSnapshotDistance = 0.0;
  double _lastSnapshotElevation = 0.0;
  double _lastSnapshotCaloriesBurned = 0.0;
  Duration _lastSnapshotElapsed = Duration.zero;

  @override
  Stream<Duration>? get elapsedStream => _timer.stream;

  @override
  Duration? get elapsed => _timer.elapsed;

  @override
  double? get distance => geolocatorSensor.distance;

  // CAMBIO (calorías): acumuladas tramo por tramo (ver _accumulate).
  @override
  double? get caloriesBurned => _calories.total;

  /// Velocidad instantánea en m/s (GPS).
  @override
  double? get speed => geolocatorSensor.speed;

  /// Velocidad promedio en m/s: distancia total / tiempo transcurrido.
  double get avgSpeed {
    final e = elapsed;
    final d = distance;
    if (e == null || d == null || e.inSeconds == 0) return 0;
    return d / e.inSeconds;
  }

  bool get isPaused => _timer.isPaused;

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

    // CAMBIO (peso): el del último registro antropométrico.
    try {
      final anthropometrics = await anthropometricRepo.getRecent(userUUID);
      _weightKg = weightForCalories(anthropometrics?.weight);
    } catch (error) {
      // Sin antropométricos la actividad se registra igual.
      _weightKg = defaultWeightKg;
      debugPrint('Could not load weight for calories: $error');
    }

    // 2. Estado limpio
    _activityID = const Uuid().v4().toUpperCase();
    _userUUID = userUUID;
    // CAMBIO (fecha): la del inicio de ESTA actividad. Antes quedaba la hora en
    // que se creó el rastreador (al abrir la app).
    date = _clock().toUtc();
    debugPrint('CyclingID: $activityID');

    _calories.reset();
    _recent.reset();
    _lastSnapshotDistance = 0.0;
    _lastSnapshotElevation = 0.0;
    _lastSnapshotCaloriesBurned = 0.0;
    _lastSnapshotElapsed = Duration.zero;

    // 3. Crear la fila en BD
    await exerciseLocalRepo.setIDs(activityID, userUUID, _categoryID, date);

    await geolocatorSensor.start(3, 4, 1, maxExpectedSpeed: 22);

    await _timerSub?.cancel();
    _timerSub = _timer.stream.listen((_) => _accumulate());
    _timer.start();
    _startSnapshotTimer();
  }

  /// Suma las calorías del tramo transcurrido desde la última vez, con la
  /// velocidad de los últimos segundos.
  void _accumulate() {
    final currentElapsed = _timer.elapsed;
    _recent.add(currentElapsed, geolocatorSensor.distance);
    _calories.add(
      elapsed: currentElapsed,
      speedKmh: _recent.speedKmh,
      weightKg: _weightKg,
    );
  }

  @override
  void pause() {
    geolocatorSensor.pause();
    _timer.pause();
    _accumulate();
    _snapshotTimer?.cancel();
  }

  @override
  void resume() {
    geolocatorSensor.resume();
    _timer.resume();
    _startSnapshotTimer();
  }

  @override
  void reset() {
    // Cancelar el timer primero para que un tick tardío no lea valores reseteados.
    _snapshotTimer?.cancel();
    _snapshotTimer = null;

    geolocatorSensor.reset();
    _timerSub?.cancel();
    _timerSub = null;
    _timer.reset();
    _calories.reset();
    _recent.reset();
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
    pause();

    final currentElapsed = elapsed;
    final currentDistance = distance;

    // CAMBIO: la regla vive en activity_save_rules.dart (la usa también la
    // pantalla de actividades).
    if (currentElapsed == null ||
        currentDistance == null ||
        !isActivitySavable(
          categoryID: _categoryID,
          elapsed: currentElapsed,
          distance: currentDistance,
        )) {
      await discard();
      throw ExerciseValidationException(
        'No es posible guardar actividades menores a 10 segundos o sin distancia recorrida',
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

    final speedList = sampleData
        .map((sample) => sample.speed)
        .whereType<double>()
        .where((value) => value.isFinite)
        .toList();

    final elevationGain = elevationList.isEmpty
        ? 0.0
        : totalElevationGain(elevationList);

    // Desnivel positivo promedio por kilómetro (m/km).
    final distanceKm = currentDistance / 1000;
    final avgElevation = distanceKm > 0 ? elevationGain / distanceKm : 0.0;

    debugPrint('Making cycling class');

    final cyclingData = Cycling(
      activityID: activityID,
      duration: currentElapsed,
      distance: currentDistance,
      caloriesBurned: _calories.total,
      elevationGain: elevationGain,
      avgElevation: avgElevation,
      // Sin sensor de pedaleo (BLE) no hay forma de medir cadencia real.
      avgCadence: 0,
      // CAMBIO (ritmo): tiempo total / distancia total (antes la media de los
      // ritmos de las muestras, incluidos los ceros).
      avgPace: calculatePace(currentElapsed, currentDistance),
      speed: maxValue(speedList),
      avgSpeed: avgSpeed,
      registeredAt: date,
    );

    debugPrint('Saving cycling');

    await exerciseLocalRepo.save(cyclingData);
    await stopAndSave();
  }

  void _startSnapshotTimer() {
    debugPrint('Starting snapshot timer for instance $_instanceId');
    _snapshotTimer?.cancel();
    _snapshotTimer = Timer.periodic(_snapshotInterval, (_) => _takeSnapshot());
  }

  Future<void> _takeSnapshot() async {
    if (_snapshotBusy || _activityID == null) return;

    final currentElapsed = elapsed;
    final currentDistance = distance;
    if (currentElapsed == null || currentDistance == null) return;

    final interval = currentElapsed - _lastSnapshotElapsed;
    if (interval.inMilliseconds <= 0) return;

    _snapshotBusy = true;
    try {
      final currentElevation = geolocatorSensor.elevation;

      _accumulate();
      final currentCalories = _calories.total;

      // Deltas respecto a los acumulados previos
      final distanceDelta = currentDistance - _lastSnapshotDistance;
      final elevationDelta = currentElevation - _lastSnapshotElevation;
      final caloriesDelta = currentCalories - _lastSnapshotCaloriesBurned;

      // CAMBIO (ritmo): sobre los últimos 15 s; en pocos segundos el GPS avanza
      // a saltos y daba ritmos falsos.
      final pace = geolocatorSensor.hasMovement
          ? calculatePace(_recent.duration, _recent.distanceMeters)
          : 0.0;
      final currentSpeed = geolocatorSensor.speed;

      final snapshotData = CyclingActivitySample(
        activityID: activityID,
        timestampMs: currentElapsed,
        distance: distanceDelta,
        calories: caloriesDelta,
        elevation: elevationDelta,
        cadence: 0,
        pace: pace,
        speed: currentSpeed,
        heartRate: 0,
        latitude: geolocatorSensor.latitude,
        longitude: geolocatorSensor.longitude,
      );

      await aerobicSampleRepo.save(snapshotData);

      _lastSnapshotDistance = currentDistance;
      _lastSnapshotElevation = currentElevation;
      _lastSnapshotCaloriesBurned = currentCalories;
      _lastSnapshotElapsed = currentElapsed;

      debugPrint(
        'Snapshot saved: activityID=$activityID '
        'distance=$distanceDelta calories=$caloriesDelta '
        'pace=$pace speed=$currentSpeed elapsed=$currentElapsed',
      );
    } catch (e, st) {
      // Un snapshot fallido nunca debe tumbar la sesión de tracking.
      debugPrint('Snapshot failed: $e\n$st');
    } finally {
      _snapshotBusy = false;
    }
  }
}
