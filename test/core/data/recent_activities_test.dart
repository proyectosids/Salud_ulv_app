import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_recent_activities.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/fake_exercise_goals.dart';

// Actividad reciente del Home, con SQLite real.

const _ana = 'ANA-UUID';

Walk _walk(String id, DateTime at) => Walk(
  activityID: id,
  userUUID: _ana,
  duration: const Duration(minutes: 10),
  caloriesBurned: 50,
  registeredAt: at,
  distance: 800,
  avgPace: 12,
  elevationGain: 0,
  avgCadence: 100,
  steps: 1000,
  avgSteps: 80,
);

Running _run(String id, DateTime at) => Running(
  activityID: id,
  userUUID: _ana,
  duration: const Duration(minutes: 15),
  caloriesBurned: 150,
  registeredAt: at,
  distance: 2100,
  avgPace: 7,
  elevationGain: 0,
  avgCadence: 160,
  avgSpeed: 2.3,
);

Cycling _ride(String id, DateTime at) => Cycling(
  activityID: id,
  userUUID: _ana,
  duration: const Duration(minutes: 23),
  caloriesBurned: 65,
  registeredAt: at,
  distance: 3590,
  avgPace: 6,
  elevationGain: 0,
  avgCadence: 0,
  avgSpeed: 2.6,
);

void main() {
  late Directory tmp;
  final walks = WalkRepo();
  final runs = RunningRepo();
  final rides = CyclingRepo();
  final useCase = GetRecentActivitiesUseCase([
    walks,
    runs,
    rides,
  ], FakeGoalUserSession(_ana));

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_recent_');
    await databaseFactoryFfi.setDatabasesPath(tmp.path);
    final db = await AppDatabase.database;
    await db.insert('Users', {
      'userUUID': _ana,
      'userCode': '0001',
      'firstname': 'Ana',
      'surname': 'Apellido',
      'lastname': 'Otro',
      'email': 'ana@example.com',
      'createdAt': '2026-09-11T05:11:49.717Z',
    });
  });

  tearDownAll(() async {
    await (await AppDatabase.database).close();
    tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    final db = await AppDatabase.database;
    await db.delete('WalkActivity');
    await db.delete('RunningActivity');
    await db.delete('CyclingActivity');
  });

  /// Como lo hace el rastreador: fila al iniciar y datos al guardar.
  Future<void> saveWalk(Walk walk) async {
    await walks.setIDs(
      walk.activityID!,
      _ana,
      ExerciseCategoryIds.walk,
      walk.registeredAt!,
    );
    await walks.save(walk);
  }

  Future<void> saveRun(Running run) async {
    await runs.setIDs(
      run.activityID!,
      _ana,
      ExerciseCategoryIds.running,
      run.registeredAt!,
    );
    await runs.save(run);
  }

  Future<void> saveRide(Cycling ride) async {
    await rides.setIDs(
      ride.activityID!,
      _ana,
      ExerciseCategoryIds.cycling,
      ride.registeredAt!,
    );
    await rides.save(ride);
  }

  test('sin actividades devuelve una lista vacía', () async {
    expect(await useCase.execute(), isEmpty);
  });

  test('una por ejercicio, la más reciente primero', () async {
    await saveWalk(_walk('walk-old', DateTime.utc(2026, 11, 1)));
    await saveWalk(_walk('walk-new', DateTime.utc(2026, 11, 20)));
    await saveRun(_run('run', DateTime.utc(2026, 11, 10)));
    await saveRide(_ride('ride', DateTime.utc(2026, 11, 25)));

    final result = await useCase.execute();

    expect(result.map((a) => a.activityID), ['ride', 'walk-new', 'run']);
  });

  test('los ejercicios sin registros no aparecen', () async {
    await saveRun(_run('run', DateTime.utc(2026, 11, 10)));

    final result = await useCase.execute();

    expect(result.single, isA<Running>());
  });

  test('ignora la actividad en curso, que aún no se ha guardado', () async {
    await saveWalk(_walk('saved', DateTime.utc(2026, 11, 1)));
    await walks.setIDs(
      'in-progress',
      _ana,
      ExerciseCategoryIds.walk,
      DateTime.utc(2026, 11, 26),
    );
    await runs.setIDs(
      'in-progress-run',
      _ana,
      ExerciseCategoryIds.running,
      DateTime.utc(2026, 11, 26),
    );

    final result = await useCase.execute();

    expect(result.map((a) => a.activityID), ['saved']);
  });

  test('sin sesión no devuelve nada', () async {
    await saveWalk(_walk('walk', DateTime.utc(2026, 11, 1)));

    final noSession = GetRecentActivitiesUseCase([
      walks,
    ], FakeGoalUserSession(null));

    expect(await noSession.execute(), isEmpty);
  });
}
