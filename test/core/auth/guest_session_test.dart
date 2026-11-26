import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/close_guest_session_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/login_guest_usecase.dart';

import '../../helpers/session_fakes.dart';

// La app ya no admite invitados: una sesión de invitado que siguiera abierta se
// cierra al abrir la app, y las demás sesiones no se tocan.

class _Preferences implements IExercisePreferencesRepo {
  WalkRecordingMode mode = WalkRecordingMode.automatic;

  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async => mode;

  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode value) async =>
      mode = value;
}

class _Users implements IUserLocalRepo {
  @override
  Future<void> save(User user) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Members implements IMemberLocalRepo {
  @override
  Future<void> saveInfo(MemberInfo memberInfo) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

String _apiToken(Object? roles) => JWT({
  'user': {'userUUID': testUserUUID},
  'roles': roles,
}).sign(SecretKey('secreto-de-prueba'), expiresIn: const Duration(days: 1));

void main() {
  late MemoryTokenStorage storage;
  late _Preferences preferences;

  Future<bool> closeGuestSession() =>
      CloseGuestSessionUseCase(storage, TokenHandler(), preferences).execute();

  setUp(() {
    storage = MemoryTokenStorage();
    preferences = _Preferences();
  });

  test('cierra la sesión que abría "Entrar como invitado"', () async {
    // El token se crea con el mismo caso de uso que usaba el botón.
    await LoginGuestUsecase(
      TokenHandler(),
      storage,
      _Users(),
      _Members(),
    ).execute();
    expect(storage.token, isNotNull);

    expect(await closeGuestSession(), isTrue);
    expect(storage.token, isNull);
    expect(preferences.mode, WalkRecordingMode.manual);
  });

  for (final roles in <Object?>[
    [RoleStrings.member],
    [RoleStrings.admin, RoleStrings.member],
    null,
  ]) {
    test('no toca una sesión con roles $roles', () async {
      final token = _apiToken(roles);
      storage.token = token;

      expect(await closeGuestSession(), isFalse);
      expect(storage.token, token);
      expect(preferences.mode, WalkRecordingMode.automatic);
    });
  }

  test('sin sesión no hace nada', () async {
    expect(await closeGuestSession(), isFalse);
    expect(preferences.mode, WalkRecordingMode.automatic);
  });
}
