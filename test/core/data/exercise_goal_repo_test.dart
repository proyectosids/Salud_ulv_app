import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/exercise_goal_repo.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// UC-208 · guardado local de metas con SQLite real (instalación nueva: usa el
// esquema de _onCreate). La migración de v6 a v7 está en
// exercise_goal_migration_test.dart.

const _ana = 'ANA-UUID';
const _beto = 'BETO-UUID';

Future<void> _insertUser(String uuid, String code) async {
  final db = await AppDatabase.database;
  await db.insert('Users', {
    'userUUID': uuid,
    'userCode': code,
    'firstname': 'Nombre',
    'surname': 'Apellido',
    'lastname': 'Otro',
    'email': '$code@ulv.edu.mx',
    'createdAt': '2026-09-11T05:11:49.717Z',
  });
}

void main() {
  late Directory tmp;
  late ExerciseGoalLocalRepo repo;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_goal_repo_');
    await databaseFactoryFfi.setDatabasesPath(tmp.path);
    await _insertUser(_ana, '0001');
    await _insertUser(_beto, '0002');
    repo = ExerciseGoalLocalRepo();
  });

  tearDownAll(() async {
    await (await AppDatabase.database).close();
    tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    final db = await AppDatabase.database;
    await db.delete('ExerciseGoal');
  });

  test('una persona sin metas devuelve una lista vacía', () async {
    expect(await repo.getAll(_ana), isEmpty);
  });

  test('guarda y lee la meta con ejercicio, cantidad y fecha', () async {
    await repo.save(
      ExerciseGoal(
        userUUID: _ana,
        categoryID: ExerciseCategoryIds.walk,
        target: 6500,
        updatedAt: DateTime(2026, 11, 24, 8, 30),
      ),
    );

    final saved = await repo.getAll(_ana);
    expect(saved, hasLength(1));
    expect(saved.single.categoryID, ExerciseCategoryIds.walk);
    expect(saved.single.target, 6500);
    expect(saved.single.updatedAt, DateTime(2026, 11, 24, 8, 30));
  });

  test('guarda decimales de kilómetros', () async {
    await repo.save(
      const ExerciseGoal(
        userUUID: _ana,
        categoryID: ExerciseCategoryIds.running,
        target: 2.5,
      ),
    );
    expect((await repo.getAll(_ana)).single.target, 2.5);
  });

  test('modificar la meta reemplaza la fila (una por persona y ejercicio)',
      () async {
    for (final target in [3.0, 5.0, 8.0]) {
      await repo.save(
        ExerciseGoal(
          userUUID: _ana,
          categoryID: ExerciseCategoryIds.cycling,
          target: target,
        ),
      );
    }

    final saved = await repo.getAll(_ana);
    expect(saved, hasLength(1));
    expect(saved.single.target, 8);
  });

  test('las metas de una persona no se mezclan con las de otra', () async {
    await repo.save(
      const ExerciseGoal(
        userUUID: _ana,
        categoryID: ExerciseCategoryIds.walk,
        target: 5000,
      ),
    );
    await repo.save(
      const ExerciseGoal(
        userUUID: _beto,
        categoryID: ExerciseCategoryIds.walk,
        target: 9000,
      ),
    );

    expect((await repo.getAll(_ana)).single.target, 5000);
    expect((await repo.getAll(_beto)).single.target, 9000);
  });

  test('guardar sin persona asignada es un error', () async {
    await expectLater(
      repo.save(
        const ExerciseGoal(categoryID: ExerciseCategoryIds.walk, target: 5000),
      ),
      throwsArgumentError,
    );
  });

  test('una meta de una persona que no existe se rechaza', () async {
    await expectLater(
      repo.save(
        const ExerciseGoal(
          userUUID: 'FANTASMA',
          categoryID: ExerciseCategoryIds.walk,
          target: 5000,
        ),
      ),
      throwsException,
    );
  });

  test('las metas desaparecen con la cuenta (ON DELETE CASCADE)', () async {
    await repo.save(
      const ExerciseGoal(
        userUUID: _beto,
        categoryID: ExerciseCategoryIds.walk,
        target: 9000,
      ),
    );

    final db = await AppDatabase.database;
    await db.delete('Users', where: 'userUUID = ?', whereArgs: [_beto]);

    expect(await repo.getAll(_beto), isEmpty);
  });
}
