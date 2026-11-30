import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/member_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/user_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/network/auth_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token.dart';
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/check_auth_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/login_usecase.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/session_fakes.dart';

// Inicio de sesión: lo que la API devuelve en el token (cuentas importadas,
// registros a medias, roles ajenos...) contra el guardado local REAL (SQLite
// del ordenador con el mismo esquema que la app).
//
// Antes, un nombre nulo, roles nulos o una matrícula repetida localmente hacían
// fallar el guardado DESPUÉS de guardar el token: sesión a medias y la pantalla
// "Could not load your account".

String _b64(Object o) =>
    base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');

String _jwt(Map<String, dynamic> payload) =>
    '${_b64({'alg': 'HS256', 'typ': 'JWT'})}.${_b64(payload)}.sig';

Map<String, dynamic> _claims({
  String uuid = 'D522DD16-097D-49F9-B982-6C18D3A4D400',
  String code = '090019',
  Object? first = 'Ana',
  Object? sur = 'Pérez',
  Object? last = 'López',
  String email = 'ana@ulv.edu.mx',
  Object? createdAt = '2026-09-11T05:11:49.717Z',
  Object? roles = const ['Member'],
  int? typeID = 2,
  int? groupID,
}) => {
  'user': {
    'userUUID': uuid,
    'userCode': code,
    'firstname': first,
    'surname': sur,
    'lastname': last,
    'email': email,
    'createdAt': createdAt,
  },
  'roles': roles,
  'groupID': groupID,
  'typeID': typeID,
  'iat': 1,
  'exp': 99999999999, // vigente
};

class _FakeAuth implements IAuthExtRepo {
  _FakeAuth(this.token);
  final String? token;
  @override
  Future<String?> loginWithEmailOrCode(String input, String password) async =>
      token;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Session extends FakeUserSession {
  _Session(MemoryTokenStorage s) : super(s);
  @override
  Future<String?> getCurrentUserUUID() async {
    final t = await tokenStorageRepo.getUserToken();
    if (t == null) return null;
    return (TokenHandler().decode(t)['user'] as Map)['userUUID'] as String;
  }
}

void main() {
  late Directory tmp;
  late MemoryTokenStorage storage;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('ulv_login_');
    await databaseFactoryFfi.setDatabasesPath(tmp.path);
  });

  tearDownAll(() => tmp.deleteSync(recursive: true));

  setUp(() async {
    storage = MemoryTokenStorage();
    final db = await AppDatabase.database;
    await db.execute('PRAGMA foreign_keys = OFF');
    await db.delete('Members');
    await db.delete('Users');
    await db.execute('PRAGMA foreign_keys = ON');
  });

  LoginUsecase loginWith(String? token, {bool online = true}) => LoginUsecase(
    _FakeAuth(token),
    TokenHandler(),
    storage,
    FakeConnection(online: online),
    UserLocalRepo(),
    MemberLocalRepo(),
  );

  /// Lo que MainWrapper comprueba al abrir: ¿hay rol local para esta sesión?
  Future<UserRole?> roleSeenByHome() => CheckAuthUsecase(
    storage,
    TokenHandler(),
    _Session(storage),
    UserLocalRepo(),
  ).execute();

  group('cuentas que antes dejaban la sesión a medias', () {
    final cases = <String, Map<String, dynamic>>{
      'segundo apellido vacío': _claims(last: ''),
      'segundo apellido nulo (cuenta importada)': _claims(last: null),
      'nombre y apellidos nulos': _claims(first: null, sur: null, last: null),
      'roles nulos (registro interrumpido)': _claims(roles: null),
      'roles vacíos': _claims(roles: <String>[]),
      'createdAt nulo': _claims(createdAt: null),
      'createdAt ilegible': _claims(createdAt: 'ayer'),
      'solo un rol que la app no conoce (Coach)': _claims(roles: ['Coach']),
      'sin tipo ni grupo (sin fila de miembro)': _claims(typeID: null),
      'acentos, ñ y emoji': _claims(first: 'María José', sur: 'Núñez', last: '😀'),
      'matrícula alfanumérica de 10': _claims(code: 'EMP-2024-1'),
      'grupo asignado': _claims(groupID: 7),
    };

    for (final entry in cases.entries) {
      test(entry.key, () async {
        await loginWith(_jwt(entry.value)).execute('x', 'y');

        expect(storage.token, isNotNull, reason: 'el token se guarda');
        expect(await roleSeenByHome(), UserRole.member);
      });
    }

    // UC-003: modo administrador desactivado en la app. Prueba original:
    // test('un Admin sigue entrando como Admin', ...) esperaba UserRole.admin.
    for (final roles in [
      ['Admin', 'Member'],
      ['Admin'],
    ]) {
      test('un administrador $roles entra como Member', () async {
        await loginWith(_jwt(_claims(roles: roles))).execute('x', 'y');
        expect(await roleSeenByHome(), UserRole.member);
      });
    }

    test('una sesión ya guardada como "Admin" se abre como Member', () {
      expect(RoleStrings.admin.toUserRole(), UserRole.member);
    });

    test('con roles ajenos más Member entra como Member', () async {
      await loginWith(
        _jwt(_claims(roles: ['Coach', 'Member'])),
      ).execute('x', 'y');
      expect(await roleSeenByHome(), UserRole.member);
    });
  });

  group('guardado local', () {
    test('misma matrícula con otro UUID (cuenta recreada) ya no bloquea', () async {
      await loginWith(
        _jwt(_claims(uuid: 'AAAAAAAA-0000-4000-8000-000000000001', code: '111111')),
      ).execute('x', 'y');

      await loginWith(
        _jwt(_claims(uuid: 'BBBBBBBB-0000-4000-8000-000000000002', code: '111111')),
      ).execute('x', 'y');

      expect(await roleSeenByHome(), UserRole.member);
      // La fila vieja se conserva (con otra matrícula), no se borra.
      final db = await AppDatabase.database;
      final rows = await db.query('Users');
      expect(rows, hasLength(2));
      expect(
        rows.where((r) => r['userCode'] == '111111').single['userUUID'],
        'BBBBBBBB-0000-4000-8000-000000000002',
      );
    });

    test('el mismo usuario inicia sesión otra vez: se actualiza', () async {
      await loginWith(_jwt(_claims(first: 'Viejo'))).execute('x', 'y');
      await loginWith(_jwt(_claims(first: 'Nuevo'))).execute('x', 'y');

      final db = await AppDatabase.database;
      final rows = await db.query('Users');
      expect(rows, hasLength(1));
      expect(rows.single['firstname'], 'Nuevo');
    });

    test('otra persona en el mismo teléfono entra sin problema', () async {
      await loginWith(
        _jwt(_claims(uuid: 'AAAAAAAA-0000-4000-8000-000000000001', code: '111111')),
      ).execute('x', 'y');
      await loginWith(
        _jwt(
          _claims(
            uuid: 'CCCCCCCC-0000-4000-8000-000000000003',
            code: '222222',
            email: 'otra@ulv.edu.mx',
          ),
        ),
      ).execute('x', 'y');
      expect(await roleSeenByHome(), UserRole.member);
    });
  });

  group('el token solo se guarda si lo local se guardó', () {
    test('si falla el guardado local no queda token (sesión a medias)', () async {
      final db = await AppDatabase.database;
      await db.execute('DROP TABLE IF EXISTS UsersBackup');
      await db.execute('ALTER TABLE Users RENAME TO UsersBackup');
      try {
        await expectLater(
          loginWith(_jwt(_claims())).execute('x', 'y'),
          throwsA(isA<AuthRequestException>()),
        );
        expect(storage.token, isNull);
      } finally {
        await db.execute('ALTER TABLE UsersBackup RENAME TO Users');
      }
    });

    test('token sin usuario: error claro y sin token guardado', () async {
      await expectLater(
        loginWith(_jwt({'roles': ['Member'], 'exp': 99999999999})).execute('x', 'y'),
        throwsA(isA<AuthRequestException>()),
      );
      expect(storage.token, isNull);
    });

    test('respuesta sin token: error (antes seguía como si nada)', () async {
      await expectLater(
        loginWith('').execute('x', 'y'),
        throwsA(isA<AuthRequestException>()),
      );
      expect(storage.token, isNull);
    });
  });

  test('con "sin conexión" de connectivity_plus igual se intenta iniciar sesión', () async {
    await loginWith(_jwt(_claims()), online: false).execute('x', 'y');
    expect(await roleSeenByHome(), UserRole.member);
  });
}
