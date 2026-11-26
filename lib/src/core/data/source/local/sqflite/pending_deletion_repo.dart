import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/activity_sync_repo.dart';
import 'package:sqflite/sqflite.dart';

/// UC-402: borra una actividad local y, si ya se había enviado, la anota para
/// borrarla también en el servidor.
Future<void> deleteActivityRow(
  Database db,
  String table,
  String userUUID,
  String activityID,
) async {
  await db.transaction((txn) async {
    await txn.rawInsert(
      'INSERT OR REPLACE INTO PendingActivityDeletion (activityID, userUUID, categoryID) '
      'SELECT activityID, userUUID, categoryID FROM $table '
      'WHERE userUUID = ? AND activityID = ? AND isSynced = 1',
      [userUUID, activityID],
    );
    await txn.delete(table, where: 'userUUID = ? AND activityID = ?', whereArgs: [userUUID, activityID]);
  });
}

class PendingDeletionRepo implements IPendingDeletionRepo {
  static const _table = 'PendingActivityDeletion';

  @override
  Future<List<PendingActivityDeletion>> getAll(String userUUID) async {
    final db = await AppDatabase.database;
    final rows = await db.query(_table, where: 'userUUID = ?', whereArgs: [userUUID]);
    return rows
        .map((row) => PendingActivityDeletion(
              activityID: row['activityID'] as String,
              categoryID: row['categoryID'] as int,
            ))
        .toList();
  }

  @override
  Future<void> remove(String activityID) async {
    final db = await AppDatabase.database;
    await db.delete(_table, where: 'activityID = ?', whereArgs: [activityID]);
  }
}
