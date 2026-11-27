// CAMBIO (historial): una actividad en curso no sale en el historial y leerlo ya
// no la borra (archivo nuevo).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _user = 'ANA-UUID';
final _date = DateTime.utc(2026, 11, 27, 8);

Walk _walk(String id) => Walk(
  activityID: id,
  duration: const Duration(minutes: 10),
  caloriesBurned: 46,
  registeredAt: _date,
  distance: 800,
  avgPace: 12.5,
  elevationGain: 0,
  avgCadence: 120,
  steps: 1200,
  avgSteps: 120,
);

Running _running(String id) => Running(
  activityID: id,
  duration: const Duration(minutes: 10),
  caloriesBurned: 174,
  registeredAt: _date,
  distance: 2000,
  avgPace: 5,
  elevationGain: 0,
  avgCadence: 170,
);

Cycling _cycling(String id) => Cycling(
  activityID: id,
  duration: const Duration(minutes: 10),
  caloriesBurned: 95,
  registeredAt: _date,
  distance: 3000,
  avgPace: 3.3,
  elevationGain: 0,
  avgCadence: 0,
);

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_activity_history_');
    await databaseFactoryFfi.setDatabasesPath(tmp.path);
    final db = await AppDatabase.database;
    await db.insert('Users', {
      'userUUID': _user,
      'userCode': '0001',
      'firstname': 'Nombre',
      'surname': 'Apellido',
      'lastname': 'Otro',
      'email': '0001@ulv.edu.mx',
      'createdAt': _date.toIso8601String(),
    });
  });

  tearDownAll(() async {
    await (await AppDatabase.database).close();
    tmp.deleteSync(recursive: true);
  });

  void check(
    String table,
    IExerciseLocalRepo Function() build,
    int categoryID,
    IPhysicalActivity Function(String id) activity,
  ) {
    test('$table: la actividad en curso se conserva y no se lista', () async {
      final repo = build();
      final id = 'ID-$table';
      await repo.setIDs(id, _user, categoryID, _date);

      expect(await repo.getAll(_user), isEmpty);

      final db = await AppDatabase.database;
      expect(
        await db.query(table, where: 'activityID = ?', whereArgs: [id]),
        hasLength(1),
      );

      await repo.save(activity(id));
      expect((await repo.getAll(_user))!.single.activityID, id);
    });
  }

  check('WalkActivity', WalkRepo.new, ExerciseCategoryIds.walk, _walk);
  check(
    'RunningActivity',
    RunningRepo.new,
    ExerciseCategoryIds.running,
    _running,
  );
  check(
    'CyclingActivity',
    CyclingRepo.new,
    ExerciseCategoryIds.cycling,
    _cycling,
  );
}
