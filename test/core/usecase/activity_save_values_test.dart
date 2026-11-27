// CAMBIO (cálculos): qué valores quedan guardados al terminar cada actividad
// (archivo nuevo). Usa un reloj fijado y sensores simulados.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_sample_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/cycling_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/running_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/walk_usecase.dart';

class _ExerciseRepo extends Fake implements IExerciseLocalRepo {
  IPhysicalActivity? saved;

  @override
  Future<void> setIDs(
    String id,
    String user,
    int category,
    DateTime date,
  ) async {}
  @override
  Future<void> save(IPhysicalActivity exercise) async => saved = exercise;
  @override
  Future<void> delete(String userUUID, String activityID) async {}
}

class _SampleRepo extends Fake implements IActivitySampleRepo {
  @override
  Future<void> save(ActivitySample data) async {}
  @override
  Future<List<IActivitySample>?> getSamples(String activityID) async => [
    ActivitySample(activityID: activityID, timestampMs: Duration.zero),
  ];
  @override
  Future<void> delete(String activityID) async {}
}

class _Session extends Fake implements ICurrentUserSession {
  @override
  Future<String?> getCurrentUserUUID() async => 'user-1';
}

class _Anthro extends Fake implements IAnthropometricLocalRepo {
  @override
  Future<Anthropometrics?> getRecent(String userUUID) async =>
      Anthropometrics(weight: 80, height: 170);
}

class _Gps extends Fake implements IGeolocator {
  double meters = 0;

  @override
  double get distance => meters;
  @override
  double get latitude => 19;
  @override
  double get longitude => -99;
  @override
  double? get startLatitude => 19;
  @override
  double? get startLongitude => -99;
  @override
  double get speed => 0;
  @override
  double get elevation => 0;
  @override
  bool get hasMovement => true;
  @override
  bool get hasReliableFix => true;
  @override
  Future<void> start(
    double minMovementDistance,
    int accuracyLevel,
    int distanceFilter, {
    double maxExpectedSpeed = 15,
  }) async {}
  @override
  void pause() {}
  @override
  void resume() {}
  @override
  void stop() {}
  @override
  void reset() {}
}

class _Accelerometer extends Fake implements IAccelerometer {
  @override
  Stream<List<double>?> get magnitude => const Stream.empty();
  @override
  Future<void> start() async {}
  @override
  void pause() {}
  @override
  void resume() {}
  @override
  void stop() {}
  @override
  void reset() {}
}

class _Pedometer implements IPlatformStepCounter {
  final controller = StreamController<PlatformStepReading>.broadcast();

  @override
  Stream<PlatformStepReading> get sessionSteps => controller.stream;
}

class _Calibration extends Fake implements IStepCalibrationRepo {
  @override
  Future<double?> loadStepLengthMeters(String userUUID) async => null;
  @override
  Future<void> saveStepLengthMeters(String userUUID, double meters) async {}
}

void main() {
  late _ExerciseRepo repo;
  late _Gps gps;
  late DateTime now;
  DateTime clock() => now;

  // El rastreador se crea al abrir la app (7:00); la actividad empieza a las 8:00.
  final opened = DateTime(2026, 11, 27, 7);
  final started = DateTime(2026, 11, 27, 8);

  setUp(() {
    repo = _ExerciseRepo();
    gps = _Gps();
    now = opened;
  });

  void afterTenMinutes(double meters) {
    now = started.add(const Duration(minutes: 10));
    gps.meters = meters;
  }

  test('caminata: fecha, ritmo, cadencia y calorías', () async {
    final pedometer = _Pedometer();
    addTearDown(pedometer.controller.close);
    final walk = WalkActivityUsecase(
      repo,
      _SampleRepo(),
      _Session(),
      _Anthro(),
      _Accelerometer(),
      gps,
      pedometer,
      _Calibration(),
      clock: clock,
    );
    now = started;
    await walk.start();
    afterTenMinutes(800);
    pedometer.controller.add(
      const PlatformStepReading(
        counterAvailable: true,
        detectorAvailable: true,
        confirmedSteps: 1200,
        liveSteps: 1200,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    await walk.save();

    final saved = repo.saved! as Walk;
    expect(saved.registeredAt, started.toUtc());
    expect(saved.duration, const Duration(minutes: 10));
    expect(saved.distance, 800);
    expect(saved.steps, 1200);
    expect(saved.avgPace, closeTo(12.5, 0.001));
    expect(saved.avgCadence, closeTo(120, 0.001));
    expect(saved.avgSteps, closeTo(120, 0.001));
    // (0.1 × 800 m + 3.5 × 10 min) × 80 kg / 200
    expect(saved.caloriesBurned, closeTo(46, 0.001));
  });

  test('running: fecha del inicio, ritmo y calorías con el peso', () async {
    final running = RunningActivityUsecase(
      repo,
      _SampleRepo(),
      _Session(),
      _Anthro(),
      _Accelerometer(),
      gps,
      clock: clock,
    );
    now = started;
    await running.start();
    afterTenMinutes(2000);

    await running.save();

    final saved = repo.saved! as Running;
    expect(saved.registeredAt, started.toUtc());
    expect(saved.avgPace, closeTo(5, 0.001));
    expect(saved.avgSpeed, closeTo(2000 / 600, 0.001));
    // (0.2 × 2000 m + 3.5 × 10 min) × 80 kg / 200
    expect(saved.caloriesBurned, closeTo(174, 0.001));
  });

  test('ciclismo: calorías según la velocidad y sin contar la pausa', () async {
    final cycling = CyclingActivityUsecase(
      repo,
      _SampleRepo(),
      _Session(),
      _Anthro(),
      gps,
      clock: clock,
    );
    now = started;
    await cycling.start();
    afterTenMinutes(3000); // 18 km/h → MET 6.8
    cycling.pause();
    now = now.add(const Duration(minutes: 20));

    await cycling.save();

    final saved = repo.saved! as Cycling;
    expect(saved.registeredAt, started.toUtc());
    expect(saved.duration, const Duration(minutes: 10));
    expect(saved.avgPace, closeTo(10 / 3, 0.001));
    // 10 min × 6.8 × 3.5 × 80 kg / 200
    expect(saved.caloriesBurned, closeTo(95.2, 0.001));
  });
}
