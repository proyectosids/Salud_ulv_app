// UC-208 · REPOSITORIO LOCAL DE METAS (archivo nuevo)
//
// Tabla ExerciseGoal (ver db_config.dart): una fila por persona y ejercicio.

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_goal_repo.dart';
import 'package:sqflite/sqflite.dart';

class ExerciseGoalLocalRepo implements IExerciseGoalRepo {
  Future<Database> get _db async => await AppDatabase.database;

  static const _table = 'ExerciseGoal';

  @override
  Future<List<ExerciseGoal>> getAll(String userUUID) async {
    try {
      final db = await _db;
      final rows = await db.query(
        _table,
        where: 'userUUID = ?',
        whereArgs: [userUUID],
      );

      return [
        for (final row in rows)
          ExerciseGoal(
            userUUID: row['userUUID'] as String,
            categoryID: row['categoryID'] as int,
            target: (row['target'] as num).toDouble(),
            updatedAt: DateTime.tryParse(row['updatedAt'] as String? ?? ''),
          ),
      ];
    } catch (e) {
      debugPrint('Error reading exercise goals: $e');
      throw Exception('Error reading exercise goals');
    }
  }

  @override
  Future<void> save(ExerciseGoal goal) async {
    final userUUID = goal.userUUID;
    if (userUUID == null) {
      throw ArgumentError('An exercise goal needs a userUUID to be saved');
    }

    try {
      final db = await _db;
      await db.insert(_table, {
        'userUUID': userUUID,
        'categoryID': goal.categoryID,
        'target': goal.target,
        'updatedAt': (goal.updatedAt ?? DateTime.now()).toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('Error saving exercise goal: $e');
      throw Exception('Error saving exercise goal');
    }
  }
}
