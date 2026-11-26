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
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/walk_usecase.dart';

// UC-202 · lo que la supervisión necesita del rastreador real de la caminata:
// saber si hay sesión iniciada y ver los pasos del podómetro aun en pausa.
//
// Se prueba con dependencias simuladas (sin sensores ni base de datos).

class _ExerciseRepo extends Fake implements IExerciseLocalRepo {
  final calls = <String>[];

  @override
  Future<void> setIDs(
    String activityID,
    String userUUID,
    int categoryID,
    DateTime date,
  ) async => calls.add('setIDs');

  @override
  Future<void> delete(String userUUID, String activityID) async =>
      calls.add('delete');

  @override
  Future<void> save(IPhysicalActivity exercise) async => calls.add('save');
}

class _SampleRepo extends Fake implements IActivitySampleRepo {
  @override
  Future<void> save(ActivitySample data) async {}

  @override
  Future<List<IActivitySample>?> getSamples(String activityID) async => [];

  @override
  Future<void> delete(String activityID) async {}
}

class _Session extends Fake implements ICurrentUserSession {
  _Session(this.uuid);

  final String? uuid;

  @override
  Future<String?> getCurrentUserUUID() async => uuid;
}

class _AnthroRepo extends Fake implements IAnthropometricLocalRepo {
  @override
  Future<Anthropometrics?> getRecent(String userUUID) async => null;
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

class _Gps extends Fake implements IGeolocator {
  @override
  double get distance => 0;
  @override
  double get latitude => 0;
  @override
  double get longitude => 0;
  @override
  double get speed => 0;
  @override
  double get elevation => 0;
  @override
  bool get hasMovement => false;
  @override
  bool get hasReliableFix => false;
  @override
  double? get startLatitude => null;
  @override
  double? get startLongitude => null;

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

class _Pedometer implements IPlatformStepCounter {
  final controller = StreamController<PlatformStepReading>.broadcast();

  @override
  Stream<PlatformStepReading> get sessionSteps => controller.stream;

  void report(int steps) => controller.add(
    PlatformStepReading(
      counterAvailable: true,
      detectorAvailable: true,
      confirmedSteps: steps,
      liveSteps: steps,
    ),
  );
}

class _Calibration extends Fake implements IStepCalibrationRepo {
  @override
  Future<double?> loadStepLengthMeters(String userUUID) async => null;

  @override
  Future<void> saveStepLengthMeters(String userUUID, double meters) async {}
}

void main() {
  late _ExerciseRepo repo;
  late _Pedometer pedometer;
  late WalkActivityUsecase walk;

  WalkActivityUsecase build({String? userUUID = 'user-1'}) {
    repo = _ExerciseRepo();
    pedometer = _Pedometer();
    return walk = WalkActivityUsecase(
      repo,
      _SampleRepo(),
      _Session(userUUID),
      _AnthroRepo(),
      _Accelerometer(),
      _Gps(),
      pedometer,
      _Calibration(),
    );
  }

  setUp(() => build());

  // Cierra cronómetros y suscripciones que start() deja abiertos.
  tearDown(() async {
    try {
      await walk.discard();
    } catch (_) {}
    await pedometer.controller.close();
  });

  group('isRunning', () {
    test('no hay sesión antes de iniciar', () {
      expect(walk.isRunning, isFalse);
    });

    test('start abre la sesión', () async {
      await walk.start();

      expect(walk.isRunning, isTrue);
      expect(repo.calls, contains('setIDs'));
    });

    test('sin sesión de usuario no se abre nada', () async {
      build(userUUID: null);

      await walk.start();

      expect(walk.isRunning, isFalse);
      expect(repo.calls, isNot(contains('setIDs')));
    });

    test('pausar no cierra la sesión', () async {
      await walk.start();

      walk.pause();

      expect(walk.isRunning, isTrue);
      expect(walk.isPaused, isTrue);
    });

    test('descartar cierra la sesión y borra lo registrado', () async {
      await walk.start();

      await walk.discard();

      expect(walk.isRunning, isFalse);
      expect(repo.calls, contains('delete'));
    });

    test('stopAndSave cierra la sesión sin borrar nada', () async {
      await walk.start();

      await walk.stopAndSave();

      expect(walk.isRunning, isFalse);
      expect(repo.calls, isNot(contains('delete')));
    });
  });

  group('platformLiveSteps', () {
    test('empieza en cero', () {
      expect(walk.platformLiveSteps, 0);
    });

    test('sigue al podómetro con la actividad en marcha', () async {
      await walk.start();

      pedometer.report(5);
      await pumpEventQueue();

      expect(walk.platformLiveSteps, 5);
      expect(walk.steps, 5);
    });

    test(
      'con la actividad en pausa lo sigue viendo, pero no suma pasos',
      () async {
        await walk.start();
        pedometer.report(5);
        await pumpEventQueue();
        expect(walk.steps, 5);

        walk.pause();
        pedometer.report(12);
        await pumpEventQueue();

        // La supervisión ve que la persona volvió a caminar...
        expect(walk.platformLiveSteps, 12);
        // ...pero esos pasos no se cuentan en la actividad mientras está en pausa.
        expect(walk.steps, 5);
      },
    );

    test('al cerrar la sesión vuelve a cero', () async {
      await walk.start();
      pedometer.report(9);
      await pumpEventQueue();

      await walk.discard();

      expect(walk.platformLiveSteps, 0);
    });
  });
}
