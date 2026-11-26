import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Migración v8 -> v9: los registros antropométricos completados se vuelven a
// enviar, porque la API anterior ignoraba sus datos avanzados.

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_anthro_migration_');
    await databaseFactoryFfi.setDatabasesPath(tmp.path);

    final old = await openDatabase(
      join(tmp.path, 'SaludULV.db'),
      version: 8,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE Anthropometrics (
            anthropometricID TEXT PRIMARY KEY NOT NULL,
            isSynced INTEGER NOT NULL DEFAULT 0,
            isModified INTEGER NOT NULL DEFAULT 0
          )
        ''');
        for (final (id, synced, modified) in [
          ('COMPLETADO', 1, 1),
          ('SOLO_BASICOS', 1, 0),
          ('PENDIENTE', 0, 0),
        ]) {
          await db.insert('Anthropometrics', {
            'anthropometricID': id,
            'isSynced': synced,
            'isModified': modified,
          });
        }
      },
    );
    await old.close();
  });

  tearDownAll(() async {
    await (await AppDatabase.database).close();
    tmp.deleteSync(recursive: true);
  });

  test('solo los completados vuelven a quedar pendientes', () async {
    final db = await AppDatabase.database;
    final rows = await db.query('Anthropometrics');

    expect(
      {for (final row in rows) row['anthropometricID']: row['isSynced']},
      {'COMPLETADO': 0, 'SOLO_BASICOS': 1, 'PENDIENTE': 0},
    );
    expect(rows, hasLength(3)); // no se pierde ningún registro
  });
}
