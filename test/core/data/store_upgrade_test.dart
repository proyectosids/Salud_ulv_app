import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/pending_deletion_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/network/exercise_controller.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/sync_activities.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/old_db_schemas.dart';
import '../../helpers/session_fakes.dart';

// Actualización desde la tienda: bases como las que tienen los usuarios (copiadas
// del historial de git) se abren con la app actual. No se pierde ninguna
// actividad, quedan pendientes de envío y se envían todas las terminadas.

typedef _Schema = Map<String, Set<String>>;

const _activityTables = ['WalkActivity', 'RunningActivity', 'CyclingActivity'];

Future<_Schema> _readSchema(Database db) async {
  final tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata'",
  );
  return {
    for (final table in tables)
      table['name'] as String: {
        for (final column in await db.rawQuery('PRAGMA table_info(${table['name']})'))
          column['name'] as String,
      },
  };
}

Future<bool> _hasTable(Database db, String name) async =>
    (await db.query('sqlite_master', where: "type = 'table' AND name = ?", whereArgs: [name]))
        .isNotEmpty;

/// Una actividad tal como la guardaba la 1.2.6 (fecha en UTC).
Map<String, Object?> _activity(
  String id,
  int categoryID, {
  int durationMs = 1800000,
  int isSynced = 0,
  Map<String, Object?> extra = const {},
}) => {
  'activityID': id,
  'userUUID': testUserUUID,
  'categoryID': categoryID,
  'registeredAt': '2026-11-15T13:30:00.123456Z',
  'duration_ms': durationMs,
  'caloriesBurned': 120.5,
  'distance': 2100.0,
  'avgPace': 14.2,
  'elevationGain': 3.5,
  'avgCadence': 98.0,
  'isSynced': isSynced,
  ...extra,
};

/// Crea la base antigua con datos y devuelve las actividades terminadas.
Future<Set<String>> _createOldDatabase(
  String path,
  List<String> schema, {
  required int version,
  required bool oldCategories,
  bool wentThrough126 = false,
}) async {
  final db = await openDatabase(
    path,
    version: version,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, _) async {
      for (final statement in schema) {
        await db.execute(statement);
      }
    },
  );

  final names = oldCategories ? ['aerobic', 'strength'] : ['walk', 'running', 'cycling'];
  for (var i = 0; i < names.length; i++) {
    await db.insert('ActivityCategory', {'categoryID': i + 1, 'categoryName': names[i]});
  }
  await db.insert('Users', {
    'userUUID': testUserUUID,
    'userCode': '1190001',
    'firstname': 'Ana',
    'surname': 'Pérez',
    'lastname': 'López',
    'email': 'ana@ejemplo.test',
    'createdAt': '2026-11-01T00:00:00.000Z',
  });
  await db.insert('Members', {'userUUID': testUserUUID, 'gender': 'F'});
  await db.insert('Anthropometrics', {
    'anthropometricID': 'anthro-1',
    'userUUID': testUserUUID,
    'height': 165.0,
    'weight': 62.0,
    'smm': 0.0,
    'fatMass': 0.0,
    'bodyFatPercentage': 0.0,
    'bmi': 22.8,
    'whr': 0.0,
    'registeredAt': '2026-11-10T00:00:00.000Z',
  });

  const walk = {'steps': 2600, 'avgSteps': 87.0};
  await db.insert('WalkActivity', _activity('walk-enviada', 1, isSynced: 1, extra: walk));
  await db.insert('WalkActivity', _activity('walk-pendiente', 1, extra: walk));
  await db.insert('WalkActivity', _activity('walk-sin-terminar', 1, durationMs: 0));
  await db.insert('WalkActivitySample', {
    'activityID': 'walk-enviada',
    'timestamp_ms': 2000,
    'latitude': 25.1,
  });
  final finished = {'walk-enviada', 'walk-pendiente'};

  if (await _hasTable(db, 'RunningActivity')) {
    const speeds = {'speed': 3.1, 'avgSpeed': 2.4};
    await db.insert(
      'RunningActivity',
      _activity('running-1', 2, isSynced: 1, extra: {...speeds, 'distance': 4000.0}),
    );
    await db.insert('RunningActivitySample', {'activityID': 'running-1'});
    finished.add('running-1');
    // En la v2 no existía la categoría de ciclismo: no podía haber paseos.
    if (!oldCategories) {
      await db.insert(
        'CyclingActivity',
        _activity('cycling-1', 3, isSynced: 1, extra: {...speeds, 'distance': 9000.0}),
      );
      finished.add('cycling-1');
    }
  }

  if (wentThrough126) {
    // La 1.2.6 solo rehacía la tabla de antropométricos al pasar a la v5.
    final rows = await db.query('Anthropometrics');
    await db.execute('DROP TABLE Anthropometrics');
    await db.execute(schemaV5.firstWhere((s) => s.contains('CREATE TABLE Anthropometrics')));
    for (final row in rows) {
      await db.insert('Anthropometrics', row);
    }
    await db.setVersion(5);
  }
  await db.close();
  return finished;
}

void main() {
  late Directory tmp;
  late _Schema freshSchema;

  Future<String> newDatabasePath(String name) async {
    final dir = Directory(join(tmp.path, name))..createSync();
    await databaseFactoryFfi.setDatabasesPath(dir.path);
    return join(dir.path, 'SaludULV.db');
  }

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_store_upgrade_');

    await newDatabasePath('nueva');
    freshSchema = await _readSchema(await AppDatabase.database);
    await AppDatabase.close();
  });

  tearDown(() => AppDatabase.close());
  tearDownAll(() => tmp.deleteSync(recursive: true));

  final scenarios = [
    (name: 'desde la 1.2.6 publicada', schema: schemaV5, version: 5, old: false, through: false),
    (name: 'desde la v1', schema: schemaV1, version: 1, old: true, through: false),
    (name: 'desde la v2', schema: schemaV2, version: 2, old: true, through: false),
    (name: 'v1 que ya pasó por la 1.2.6', schema: schemaV1, version: 1, old: true, through: true),
  ];

  for (final scenario in scenarios) {
    test('${scenario.name}: conserva las actividades y las envía', () async {
      final path = await newDatabasePath(scenario.name.replaceAll(' ', '_'));
      final finished = await _createOldDatabase(
        path,
        scenario.schema,
        version: scenario.version,
        oldCategories: scenario.old,
        wentThrough126: scenario.through,
      );

      final db = await AppDatabase.database;

      expect(await _readSchema(db), freshSchema);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(
        [for (final row in await db.query('ActivityCategory', orderBy: 'categoryID')) row['categoryName']],
        ['walk', 'running', 'cycling'],
      );
      expect(await db.query('Users'), hasLength(1));
      expect(await db.query('Anthropometrics'), hasLength(1));
      expect(await db.query('WalkActivitySample'), hasLength(1));

      final stored = <String>{};
      for (final table in _activityTables) {
        for (final row in await db.query(table)) {
          stored.add(row['activityID'] as String);
          expect(row['isSynced'], 0, reason: '${row['activityID']} debe volver a enviarse');
          expect(row['categoryID'], _activityTables.indexOf(table) + 1);
        }
      }
      expect(stored, {...finished, 'walk-sin-terminar'});

      // Envío real con los repositorios de la app; solo la red es simulada.
      final sent = <String>[];
      final storage = MemoryTokenStorage('token');
      final sync = SyncActivitiesUseCase(
        [WalkRepo(), RunningRepo(), CyclingRepo()],
        PendingDeletionRepo(),
        ExerciseController(
          client: MockClient((request) async {
            sent.add((jsonDecode(request.body) as Map<String, dynamic>)['activityID'] as String);
            return http.Response('{}', 200);
          }),
          tokenStorage: storage,
          apiUri: (route) => Uri.parse('http://api.test$route'),
        ),
        FakeUserSession(storage),
      );

      expect(await sync.execute(), isTrue);
      expect(sent, unorderedEquals(finished));
      sent.clear();
      expect(await sync.execute(), isTrue);
      expect(sent, isEmpty, reason: 'no se envían dos veces');

      // Después de actualizar se pueden registrar los tres tipos.
      final now = DateTime.utc(2026, 11, 30, 12);
      await WalkRepo().setIDs('nueva-walk', testUserUUID, 1, now);
      await RunningRepo().setIDs('nueva-running', testUserUUID, 2, now);
      await CyclingRepo().setIDs('nueva-cycling', testUserUUID, 3, now);
    });
  }
}
