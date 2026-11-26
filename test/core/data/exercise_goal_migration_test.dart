import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/exercise_goal_repo.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// UC-208 · migración v6 -> v7: una instalación que ya existe gana la tabla de
// metas sin perder sus datos.

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_goal_migration_');
    await databaseFactoryFfi.setDatabasesPath(tmp.path);

    // Base "vieja": versión 6, sin tabla de metas y con un usuario y una
    // caminata ya guardados.
    final old = await openDatabase(
      join(tmp.path, 'SaludULV.db'),
      version: 6,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE Users (
            userUUID TEXT PRIMARY KEY NOT NULL,
            userCode TEXT UNIQUE NOT NULL,
            firstname TEXT NOT NULL, surname TEXT NOT NULL,
            lastname TEXT NOT NULL, email TEXT NOT NULL,
            currentRole TEXT DEFAULT NULL, roles TEXT DEFAULT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE ActivityCategory (
            categoryID INTEGER PRIMARY KEY, categoryName TEXT NOT NULL
          )
        ''');
        // Las instalaciones anteriores ya traen las categorías sembradas.
        for (final (id, name) in [(1, 'walk'), (2, 'running'), (3, 'cycling')]) {
          await db.insert('ActivityCategory', {
            'categoryID': id,
            'categoryName': name,
          });
        }
        await db.insert('Users', {
          'userUUID': 'VIEJO',
          'userCode': '0099',
          'firstname': 'A',
          'surname': 'B',
          'lastname': 'C',
          'email': 'a@ulv.edu.mx',
          'createdAt': '2026-01-01T00:00:00.000Z',
        });
      },
    );
    await old.close();
  });

  tearDownAll(() async {
    await (await AppDatabase.database).close();
    tmp.deleteSync(recursive: true);
  });

  test('al abrir una base v6 se crea la tabla ExerciseGoal', () async {
    final db = await AppDatabase.database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name = 'ExerciseGoal'",
    );
    expect(tables, hasLength(1));
    expect(await db.getVersion(), 9); // v9: reenvío de antropométricos
  });

  test('los datos que ya existían se conservan', () async {
    final db = await AppDatabase.database;
    final users = await db.query('Users');
    expect(users.single['userUUID'], 'VIEJO');
  });

  test('la tabla migrada guarda y modifica metas', () async {
    final repo = ExerciseGoalLocalRepo();
    await repo.save(
      const ExerciseGoal(
        userUUID: 'VIEJO',
        categoryID: ExerciseCategoryIds.walk,
        target: 4500,
      ),
    );
    await repo.save(
      const ExerciseGoal(
        userUUID: 'VIEJO',
        categoryID: ExerciseCategoryIds.walk,
        target: 5200,
      ),
    );

    final saved = await repo.getAll('VIEJO');
    expect(saved, hasLength(1));
    expect(saved.single.target, 5200);
  });
}
