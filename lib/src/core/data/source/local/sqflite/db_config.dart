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
  static const int _version = 5;

  static Future<Database> get database async {
  try {
    _db ??= await _initDatabase();
    return _db!;
  } catch (e, st) {
    debugPrint('DB open failed: $e\n$st');
    rethrow;
  }
}

  // ---------------------------------------------------------------------------
  // MIGRATIONS
  // Key = the version this migration upgrades the DB TO.
  // Only runs on existing installs. Fresh installs use _onCreate.
  // Never edit a migration that has already shipped; add a new one instead.
  // ---------------------------------------------------------------------------
  static final Map<int, Future<void> Function(Database db)> _migrations = {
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

    // ---- Running ----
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

    // ---- Cycling ----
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
}
