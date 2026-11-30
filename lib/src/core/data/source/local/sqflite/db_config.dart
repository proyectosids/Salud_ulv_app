import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static Database? _db;
  AppDatabase._instance();
  static final AppDatabase instance = AppDatabase._instance();

  /// Bump this every time you add a migration below
  /// (and update _onCreate with the same change).
  /// 
  // Both db and migration version number have to be the same
  // UC-202: v6 añade WalkActivity.recordingMode
  // UC-208: v7 añade la tabla ExerciseGoal (metas de ejercicio)
  // UC-402: v8 envío por actividad (borrados pendientes y reenvío del historial)
  // Antropométricos: v9 reenvía los registros completados (datos avanzados)
  // Actualización desde la tienda: v10 repara bases que vienen de antes de la 1.2.6
  static const int _version = 10;

  static Future<Database> get database async {
  try {
    _db ??= await _initDatabase();
    return _db!;
  } catch (e, st) {
    debugPrint('DB open failed: $e\n$st');
    rethrow;
  }
}

  /// Solo para pruebas: permite abrir otra base en la misma ejecución.
  @visibleForTesting
  static Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // ---------------------------------------------------------------------------
  // MIGRATIONS
  // Key = the version this migration upgrades the DB TO.
  // Only runs on existing installs. Fresh installs use _onCreate.
  // Never edit a migration that has already shipped; add a new one instead.
  // ---------------------------------------------------------------------------
  static final Map<int, Future<void> Function(Database db)> _migrations = {
    // La app no tiene los pasos 2 a 4: un teléfono que empezó con una versión
    // anterior a la 1.2.6 puede seguir sin las tablas de correr y ciclismo, o con
    // las categorías viejas (sin ciclismo). Solo agrega o corrige lo que falte;
    // no borra datos, y en una base sana no cambia nada.
    // Si más adelante cambian las tablas de correr o ciclismo, deja aquí una copia
    // de cómo eran en la v10 antes de modificar _createRunningTables/Cycling.
    10: (db) async {
      // Toda base real tiene esta tabla desde la v1; sin ella no hay qué reparar.
      if (!await _tableExists(db, 'ActivityCategory')) return;
      await _repairActivityCategories(db);
      if (!await _tableExists(db, 'RunningActivity')) {
        await _createRunningTables(db);
      }
      if (!await _tableExists(db, 'CyclingActivity')) {
        await _createCyclingTables(db);
      }
      // Cada tabla guarda un solo tipo; las bases v2 podían tener otro número.
      for (final entry in const {
        'WalkActivity': ExerciseCategoryIds.walk,
        'RunningActivity': ExerciseCategoryIds.running,
        'CyclingActivity': ExerciseCategoryIds.cycling,
      }.entries) {
        if (await _tableExists(db, entry.key)) {
          await db.update(entry.key, {'categoryID': entry.value});
        }
      }
    },
    // UC-208: metas de ejercicio (una por persona y ejercicio). Es una tabla
    // nueva: no toca datos existentes. Debe ser idéntica a la de _onCreate.
    7: (db) async {
      await _createExerciseGoalTable(db);
    },
    // UC-402: el envío semanal marcaba como enviadas las actividades que sumaba;
    // la API nueva no las tiene, así que se vuelven a enviar una por una.
    8: (db) async {
      await _createPendingDeletionTable(db);
      final existing = await db.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table' AND name IN ('WalkActivity', 'RunningActivity', 'CyclingActivity')",
      );
      for (final table in existing) {
        await db.execute('UPDATE ${table['name']} SET isSynced = 0');
      }
    },
    // Antropométricos: la API anterior ignoraba los datos avanzados de un
    // registro que ya había llegado solo con los básicos, y la app lo daba por
    // enviado. Los registros completados (isModified = 1) se envían otra vez;
    // la API nueva rellena lo que le falte y no cambia lo que ya tenga.
    9: (db) async {
      final existing = await db.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table' AND name = 'Anthropometrics'",
      );
      if (existing.isNotEmpty) {
        await db.execute(
          'UPDATE Anthropometrics SET isSynced = 0 WHERE isModified = 1',
        );
      }
    },
    // UC-202: cómo se registró cada caminata ('manual' | 'automatic'). Solo es
    // local (no se envía a la API). Las caminatas anteriores quedan como manual.
    6: (db) async {
      await db.execute(
        "ALTER TABLE WalkActivity ADD COLUMN recordingMode TEXT NOT NULL DEFAULT 'manual'",
      );
    },
    5: (db) async {
      await db.execute('''
      CREATE TABLE Anthropometrics_new (
        anthropometricID TEXT PRIMARY KEY NOT NULL,
        userUUID TEXT NOT NULL,
        height REAL NOT NULL DEFAULT 0,
        weight REAL NOT NULL DEFAULT 0,
        smm REAL  NOT NULL DEFAULT 0,
        fatMass REAL NOT NULL DEFAULT 0,
        bodyFatPercentage REAL NOT NULL DEFAULT 0,
        bmi REAL NOT NULL DEFAULT 0,
        whr REAL NOT NULL DEFAULT 0,
        registeredAt TEXT NOT NULL,

        isSynced INTEGER NOT NULL DEFAULT 0,
        isModified INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');

      await db.execute('''
    INSERT INTO Anthropometrics_new (
      anthropometricID, userUUID, height, weight, smm,
      fatMass, bodyFatPercentage, bmi, whr, registeredAt, isSynced
    )
    SELECT
      anthropometricID, userUUID, height, weight, smm,
      fatMass, bodyFatPercentage, bmi, whr, registeredAt, isSynced
    FROM Anthropometrics
  ''');

      await db.execute('DROP TABLE Anthropometrics');
      await db.execute(
        'ALTER TABLE Anthropometrics_new RENAME TO Anthropometrics',
      );
    },
  };

  static Future<Database> _initDatabase() async {
    final String path = join(await getDatabasesPath(), 'SaludULV.db');

    return openDatabase(
      path,
      version: _version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    for (var v = oldVersion + 1; v <= newVersion; v++) {
      final migration = _migrations[v];
      if (migration != null) {
        await migration(db);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // CREATE: must ALWAYS describe the LATEST schema.
  // ---------------------------------------------------------------------------
  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE Users (
        userUUID TEXT PRIMARY KEY NOT NULL,
        userCode TEXT UNIQUE NOT NULL,
        firstname TEXT NOT NULL,
        surname TEXT NOT NULL,
        lastname TEXT NOT NULL,
        email TEXT NOT NULL,
        currentRole TEXT DEFAULT NULL,
        roles TEXT DEFAULT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE Members (
        userUUID TEXT PRIMARY KEY,
        groupID INTEGER NULL,
        typeID INTEGER NULL,

        dateOfBirth TEXT DEFAULT NULL,
        age INTEGER DEFAULT NULL,
        level INTEGER NULL DEFAULT 0,
        gender TEXT DEFAULT NULL,

        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE Anthropometrics (
        anthropometricID TEXT PRIMARY KEY NOT NULL,
        userUUID TEXT NOT NULL,
        height REAL NOT NULL DEFAULT 0,
        weight REAL NOT NULL DEFAULT 0,
        smm REAL  NOT NULL DEFAULT 0,
        fatMass REAL NOT NULL DEFAULT 0,
        bodyFatPercentage REAL NOT NULL DEFAULT 0,
        bmi REAL NOT NULL DEFAULT 0,
        whr REAL NOT NULL DEFAULT 0,
        registeredAt TEXT NOT NULL,

        isSynced INTEGER NOT NULL DEFAULT 0,
        isModified INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');

    // Categories
    await db.execute('''
      CREATE TABLE ActivityCategory (
        categoryID INTEGER PRIMARY KEY,
        categoryName TEXT NOT NULL
      )
    ''');

    // Seed categories
    await db.insert('ActivityCategory', {
      'categoryID': ExerciseCategoryIds.walk,
      'categoryName': 'walk',
    });
    await db.insert('ActivityCategory', {
      'categoryID': ExerciseCategoryIds.running,
      'categoryName': 'running',
    });
    await db.insert('ActivityCategory', {
      'categoryID': ExerciseCategoryIds.cycling,
      'categoryName': 'cycling',
    });

    // ---- Walk ----
    await db.execute('''
      CREATE TABLE WalkActivity (
        activityID TEXT PRIMARY KEY NOT NULL,
        userUUID TEXT NOT NULL,
        categoryID INTEGER NOT NULL REFERENCES ActivityCategory(categoryID),
        registeredAt TEXT NOT NULL,

        duration_ms INTEGER DEFAULT 0,
        caloriesBurned REAL DEFAULT 0,

        distance REAL DEFAULT 0,
        avgPace REAL DEFAULT 0,
        elevationGain REAL DEFAULT 0,
        avgCadence REAL DEFAULT 0,
        heartRate REAL DEFAULT 0,

        steps INTEGER DEFAULT 0,
        avgSteps REAL DEFAULT 0,

        recordingMode TEXT NOT NULL DEFAULT 'manual',

        isSynced INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    '''); // Steps default 0 to allow devices with no accelerometer

    await db.execute('''
      CREATE INDEX idx_WalkActivity_activity_useruuid
      ON WalkActivity(activityID, userUUID)
    ''');

    // Exercise cache (steps just for walking)
    await db.execute('''
      CREATE TABLE WalkActivitySample (
        sampleID INTEGER PRIMARY KEY AUTOINCREMENT,
        activityID TEXT NOT NULL,

        timestamp_ms INTEGER DEFAULT 0,

        heartRate INTEGER DEFAULT 0,
        distance REAL DEFAULT 0,
        calories REAL DEFAULT 0,
        steps INTEGER DEFAULT 0,
        pace REAL DEFAULT 0,
        speed REAL DEFAULT 0,
        cadence REAL DEFAULT 0,
        elevation REAL DEFAULT 0,

        latitude REAL DEFAULT 0,
        longitude REAL DEFAULT 0,

        FOREIGN KEY (activityID) REFERENCES WalkActivity (activityID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_WalkActivitySample_activity_timestamp
      ON WalkActivitySample(activityID, timestamp_ms)
    ''');

    await _createRunningTables(db);
    await _createCyclingTables(db);
    await _createExerciseGoalTable(db); // UC-208
    await _createPendingDeletionTable(db); // UC-402
  }

  static Future<bool> _tableExists(Database db, String name) async {
    final rows = await db.query(
      'sqlite_master',
      columns: ['name'],
      where: "type = 'table' AND name = ?",
      whereArgs: [name],
    );
    return rows.isNotEmpty;
  }

  // Deja las tres categorías con su nombre actual. Se inserta o se renombra sin
  // reemplazar filas: las actividades guardadas apuntan a ellas.
  static Future<void> _repairActivityCategories(Database db) async {
    for (final entry in const {
      ExerciseCategoryIds.walk: 'walk',
      ExerciseCategoryIds.running: 'running',
      ExerciseCategoryIds.cycling: 'cycling',
    }.entries) {
      await db.insert('ActivityCategory', {
        'categoryID': entry.key,
        'categoryName': entry.value,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await db.update(
        'ActivityCategory',
        {'categoryName': entry.value},
        where: 'categoryID = ?',
        whereArgs: [entry.key],
      );
    }
  }

  // ---- Running ----
  // La usan _onCreate y la migración 10.
  static Future<void> _createRunningTables(Database db) async {
    await db.execute('''
      CREATE TABLE RunningActivity (
        activityID TEXT PRIMARY KEY NOT NULL,
        userUUID TEXT NOT NULL,
        categoryID INTEGER NOT NULL REFERENCES ActivityCategory(categoryID),
        registeredAt TEXT NOT NULL,

        duration_ms INTEGER DEFAULT 0,
        caloriesBurned REAL DEFAULT 0,

        distance REAL DEFAULT 0,
        avgPace REAL DEFAULT 0,
        elevationGain REAL DEFAULT 0,
        avgCadence REAL DEFAULT 0,
        heartRate REAL DEFAULT 0,

        speed REAL DEFAULT 0,
        avgSpeed REAL DEFAULT 0,

        isSynced INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_RunningActivity_activity_useruuid
      ON RunningActivity(activityID, userUUID)
    ''');

    await db.execute('''
      CREATE TABLE RunningActivitySample (
        sampleID INTEGER PRIMARY KEY AUTOINCREMENT,
        activityID TEXT NOT NULL,

        timestamp_ms INTEGER DEFAULT 0,

        heartRate INTEGER DEFAULT 0,
        distance REAL DEFAULT 0,
        calories REAL DEFAULT 0,
        pace REAL DEFAULT 0,
        speed REAL DEFAULT 0,
        cadence REAL DEFAULT 0,
        elevation REAL DEFAULT 0,

        latitude REAL DEFAULT 0,
        longitude REAL DEFAULT 0,

        FOREIGN KEY (activityID) REFERENCES RunningActivity (activityID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_RunningActivitySample_activity_timestamp
      ON RunningActivitySample(activityID, timestamp_ms)
    ''');
  }

  // ---- Cycling ----
  // La usan _onCreate y la migración 10.
  static Future<void> _createCyclingTables(Database db) async {
    await db.execute('''
      CREATE TABLE CyclingActivity (
        activityID TEXT PRIMARY KEY NOT NULL,
        userUUID TEXT NOT NULL,
        categoryID INTEGER NOT NULL REFERENCES ActivityCategory(categoryID),
        registeredAt TEXT NOT NULL,

        duration_ms INTEGER DEFAULT 0,
        caloriesBurned REAL DEFAULT 0,

        distance REAL DEFAULT 0,
        avgPace REAL DEFAULT 0,
        elevationGain REAL DEFAULT 0,
        avgElevationGain REAL DEFAULT 0,
        avgCadence REAL DEFAULT 0,
        heartRate REAL DEFAULT 0,

        speed REAL DEFAULT 0,
        avgSpeed REAL DEFAULT 0,

        isSynced INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_CyclingActivity_activity_useruuid
      ON CyclingActivity(activityID, userUUID)
    ''');

    await db.execute('''
      CREATE TABLE CyclingActivitySample (
        sampleID INTEGER PRIMARY KEY AUTOINCREMENT,
        activityID TEXT NOT NULL,

        timestamp_ms INTEGER DEFAULT 0,

        heartRate INTEGER DEFAULT 0,
        distance REAL DEFAULT 0,
        calories REAL DEFAULT 0,
        pace REAL DEFAULT 0,
        speed REAL DEFAULT 0,
        cadence REAL DEFAULT 0,
        elevation REAL DEFAULT 0,

        latitude REAL DEFAULT 0,
        longitude REAL DEFAULT 0,

        FOREIGN KEY (activityID) REFERENCES CyclingActivity (activityID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_CyclingActivitySample_activity_timestamp
      ON CyclingActivitySample(activityID, timestamp_ms)
    ''');
  }

  // UC-402: actividades ya enviadas que se borraron en el teléfono.
  static Future<void> _createPendingDeletionTable(Database db) async {
    await db.execute('''
      CREATE TABLE PendingActivityDeletion (
        activityID TEXT PRIMARY KEY NOT NULL,
        userUUID TEXT NOT NULL,
        categoryID INTEGER NOT NULL,
        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');
  }

  // UC-208: metas de ejercicio. Una fila por persona y ejercicio (la llave
  // primaria compuesta evita duplicados y permite reemplazar al modificar).
  // La unidad no se guarda: la determina el ejercicio (pasos o km).
  static Future<void> _createExerciseGoalTable(Database db) async {
    await db.execute('''
      CREATE TABLE ExerciseGoal (
        userUUID TEXT NOT NULL,
        categoryID INTEGER NOT NULL REFERENCES ActivityCategory(categoryID),
        target REAL NOT NULL,
        updatedAt TEXT NOT NULL,

        PRIMARY KEY (userUUID, categoryID),
        FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
      )
    ''');
  }
}
