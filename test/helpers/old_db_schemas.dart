// GENERADO desde el historial de git: copia exacta de los CREATE de versiones
// anteriores de la base local. No editar a mano; sirve para probar la
// actualización sobre bases como las que tienen los usuarios.

/// Base v1 (commit 8d99d74, versión 4.0.0).
const schemaV1 = <String>[
  '''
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
        
  ''',
  '''
          CREATE TABLE Members (
            userUUID TEXT PRIMARY KEY REFERENCES Users(userUUID),
            groupID INTEGER NULL,
            typeID INTERGET NULL,

            dateOfBirth TEXT DEFAULT NULL,
            age INTEGER DEFAULT NULL,
            level INTEGER NULL DEFAULT 0,
            gender TEXT DEFAULT NULL
            
          )
        
  ''',
  '''
        CREATE TABLE Anthropometrics (
          anthropometricID TEXT PRIMARY KEY NOT NULL,
          userUUID TEXT NOT NULL REFERENCES Users(userUUID),
          height REAL NOT NULL,
          weight REAL NOT NULL,
          smm REAL NOT NULL,
          fatMass REAL NOT NULL,
          bodyFatPercentage REAL NOT NULL,
          bmi REAL NOT NULL,
          whr REAL NOT NULL,
          registeredAt TEXT NOT NULL,
          
          isSynced INTEGER NOT NULL DEFAULT 0
        )
      
  ''',
  '''
        CREATE TABLE ActivityCategory (
          categoryID INTEGER PRIMARY KEY,
          categoryName TEXT NOT NULL
        )
      
  ''',
  '''
        CREATE TABLE WalkActivity (
          activityID TEXT PRIMARY KEY NOT NULL,
          userUUID TEXT NOT NULL REFERENCES Users(userUUID),
          categoryID INTEGER NOT NULL REFERENCES ActivityCategory(categoryID),

          duration_ms INTEGER DEFAULT NULL,
          caloriesBurned REAL DEFAULT NULL,
          registeredAt TEXT DEFAULT NULL,

          distance REAL DEFAULT NULL,
          avgPace REAL DEFAULT NULL,
          elevationGain REAL DEFAULT NULL,
          avgCadence REAL DEFAULT NULL,
          heartRate REAL DEFAULT NULL,

          steps INTEGER DEFAULT NULL,
          avgSteps REAL DEFAULT NULL,

          isSynced INTEGER NOT NULL DEFAULT 0
        )
      
  ''',
  '''
        CREATE INDEX idx_WalkActivity_activity_useruuid
        ON WalkActivity(activityID, userUUID)
      
  ''',
  '''
        CREATE TABLE WalkActivitySample (
          sampleID INTEGER PRIMARY KEY AUTOINCREMENT,
          activityID TEXT NOT NULL REFERENCES WalkActivity(activityID),

          timestamp_ms INTEGER NOT NULL,

          heartRate INTEGER DEFAULT NULL,
          distance REAL DEFAULT NULL,
          calories REAL DEFAULT NULL,
          steps INTEGER DEFAULT NULL,
          pace REAL DEFAULT NULL,
          speed REAL DEFAULT NULL,
          cadence REAL DEFAULT NULL,
          elevation REAL DEFAULT NULL,

          latitude REAL DEFAULT NULL,
          longitude REAL DEFAULT NULL
        )
      
  ''',
  '''
        CREATE INDEX idx_WalkActivitySample_activity_timestamp
        ON WalkActivitySample(activityID, timestamp_ms)
      
  ''',
];

/// Base v2 (commit 2f0ba34, versión 1.1.4).
const schemaV2 = <String>[
  '''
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
        
  ''',
  '''
          CREATE TABLE Members (
            userUUID TEXT PRIMARY KEY,
            groupID INTEGER NULL,
            typeID INTERGER NULL,

            dateOfBirth TEXT DEFAULT NULL,
            age INTEGER DEFAULT NULL,
            level INTEGER NULL DEFAULT 0,
            gender TEXT DEFAULT NULL,
            
            FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
          )
        
  ''',
  '''
        CREATE TABLE Anthropometrics (
          anthropometricID TEXT PRIMARY KEY NOT NULL,
          userUUID TEXT NOT NULL,
          height REAL NOT NULL,
          weight REAL NOT NULL,
          smm REAL NOT NULL,
          fatMass REAL NOT NULL,
          bodyFatPercentage REAL NOT NULL,
          bmi REAL NOT NULL,
          whr REAL NOT NULL,
          registeredAt TEXT NOT NULL,
          
          isSynced INTEGER NOT NULL DEFAULT 0,

          FOREIGN KEY (userUUID) REFERENCES Users (userUUID) ON DELETE CASCADE
        )
      
  ''',
  '''
        CREATE TABLE ActivityCategory (
          categoryID INTEGER PRIMARY KEY,
          categoryName TEXT NOT NULL
        )
      
  ''',
  '''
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
      
  ''',
  '''
        CREATE INDEX idx_WalkActivity_activity_useruuid
        ON WalkActivity(activityID, userUUID)
      
  ''',
  '''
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
      
  ''',
  '''
        CREATE INDEX idx_WalkActivitySample_activity_timestamp
        ON WalkActivitySample(activityID, timestamp_ms)
      
  ''',
  '''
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
      
  ''',
  '''
        CREATE INDEX idx_RunningActivity_activity_useruuid
        ON RunningActivity(activityID, userUUID)
      
  ''',
  '''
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
      
  ''',
  '''
        CREATE INDEX idx_RunningActivitySample_activity_timestamp
        ON RunningActivitySample(activityID, timestamp_ms)
      
  ''',
  '''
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
      
  ''',
  '''
        CREATE INDEX idx_CyclingActivity_activity_useruuid
        ON CyclingActivity(activityID, userUUID)
      
  ''',
  '''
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
      
  ''',
  '''
        CREATE INDEX idx_CyclingActivitySample_activity_timestamp
        ON CyclingActivitySample(activityID, timestamp_ms)
      
  ''',
];

/// Base v5 (commit 8b9b7cc, versión 1.2.6, la publicada).
const schemaV5 = <String>[
  '''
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
    
  ''',
  '''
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
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE TABLE ActivityCategory (
        categoryID INTEGER PRIMARY KEY,
        categoryName TEXT NOT NULL
      )
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE INDEX idx_WalkActivity_activity_useruuid
      ON WalkActivity(activityID, userUUID)
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE INDEX idx_WalkActivitySample_activity_timestamp
      ON WalkActivitySample(activityID, timestamp_ms)
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE INDEX idx_RunningActivity_activity_useruuid
      ON RunningActivity(activityID, userUUID)
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE INDEX idx_RunningActivitySample_activity_timestamp
      ON RunningActivitySample(activityID, timestamp_ms)
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE INDEX idx_CyclingActivity_activity_useruuid
      ON CyclingActivity(activityID, userUUID)
    
  ''',
  '''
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
    
  ''',
  '''
      CREATE INDEX idx_CyclingActivitySample_activity_timestamp
      ON CyclingActivitySample(activityID, timestamp_ms)
    
  ''',
];
