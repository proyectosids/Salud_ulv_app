// Dobles de la sesión para las pruebas.

import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';

const testUserUUID = 'b0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11';
const otherUserUUID = 'c1ffcd00-0d1c-4f09-8c7e-7cc0ce491b22';

class MemoryTokenStorage implements ITokenStorageRepo {
  String? token;
  MemoryTokenStorage([this.token]);

  @override
  Future<String?> getUserToken() async => token;
  @override
  Future<void> saveUserToken(String value) async => token = value;
  @override
  Future<void> deleteToken() async => token = null;
  @override
  Future<String?> getOTPToken() async => null;
  @override
  Future<void> saveOTPToken(String value) async {}
}

/// Cualquier texto es un token; los que contienen "expired" están vencidos.
class FakeTokenRepo implements ITokenRepo {
  @override
  Map<String, dynamic> decode(String token) => {};
  @override
  bool isExpired(String token) => token.contains('expired');
}

class FakeUserSession implements ICurrentUserSession {
  FakeUserSession(this.tokenStorageRepo, {this.userUUID = testUserUUID});

  final String userUUID;

  @override
  final ITokenStorageRepo tokenStorageRepo;

  @override
  ITokenRepo get tokenRepo => FakeTokenRepo();

  @override
  Future<String?> getCurrentUserUUID() async =>
      tokenStorageRepo is MemoryTokenStorage &&
          (tokenStorageRepo as MemoryTokenStorage).token == null
      ? null
      : userUUID;
}

class FakeConnection implements ICheckConnectionRepo {
  bool online;
  FakeConnection({this.online = true});

  @override
  Future<bool> hasConnection() async => online;
}
